import os
import uuid

from flask import Blueprint, abort, current_app, flash, jsonify, redirect, render_template, request, send_from_directory, url_for
from flask_login import current_user
from sqlalchemy import func

from ..constants import (
    ACTIVE_STATUSES,
    AVAILABILITY_OFFLINE,
    RELEASE_REASONS,
    RIDER_ACTION_LABELS,
    RIDER_RELEASABLE,
    ROLE_RIDER,
    STATUS_COMPLETED,
    STATUS_PENDING,
    VERIFICATION_APPROVED,
)
from ..extensions import db, limiter
from ..models import RiderDecline, RiderEarning, ServiceRequest
from ..forms import GCashForm
from ..services import (
    accept_request,
    advance_status,
    decline_request,
    next_statuses,
    release_job,
    save_rider_location,
    set_availability,
)
from ..utils import role_required

bp = Blueprint("rider", __name__, url_prefix="/rider")


def get_own_job_or_404(request_id):
    req = db.session.get(ServiceRequest, request_id)
    if req is None or req.rider_id != current_user.rider_profile.id:
        abort(404)
    return req


@bp.route("/availability", methods=["POST"])
@role_required(ROLE_RIDER)
def update_availability():
    ok, message = set_availability(current_user.rider_profile, request.form.get("availability", ""))
    flash(message, "success" if ok else "error")
    return redirect(url_for("main.rider_dashboard"))


@bp.route("/requests")
@role_required(ROLE_RIDER)
def available_requests():
    rider = current_user.rider_profile
    declined = db.select(RiderDecline.request_id).where(RiderDecline.rider_id == rider.id)
    query = ServiceRequest.query.filter(
            ServiceRequest.status == STATUS_PENDING,
            ServiceRequest.id.not_in(declined),
        )
    pagination = (
        query
        .order_by(ServiceRequest.created_at.asc(), ServiceRequest.id.asc())
        .paginate(page=request.args.get("page", 1, type=int), per_page=20, error_out=False)
    )
    return render_template(
        "rider/available.html",
        pagination=pagination,
        distances={},
        has_position=False,
        approved=rider.verification_status == VERIFICATION_APPROVED,
        offline=rider.availability_status == AVAILABILITY_OFFLINE,
    )


@bp.route("/requests/<int:request_id>/accept", methods=["POST"])
@role_required(ROLE_RIDER)
def accept(request_id):
    ok, message = accept_request(request_id, current_user.rider_profile)
    flash(message, "success" if ok else "error")
    if ok:
        return redirect(url_for("rider.job_detail", request_id=request_id))
    return redirect(url_for("rider.available_requests"))


@bp.route("/requests/<int:request_id>/decline", methods=["POST"])
@role_required(ROLE_RIDER)
def decline(request_id):
    ok, message = decline_request(request_id, current_user.rider_profile)
    flash(message, "info" if ok else "error")
    return redirect(url_for("rider.available_requests"))


@bp.route("/jobs")
@role_required(ROLE_RIDER)
def my_jobs():
    rider = current_user.rider_profile
    jobs = (
        ServiceRequest.query.filter_by(rider_id=rider.id)
        .order_by(ServiceRequest.created_at.desc(), ServiceRequest.id.desc())
        .all()
    )
    active = [j for j in jobs if j.status in ACTIVE_STATUSES]
    pagination = (
        ServiceRequest.query.filter_by(rider_id=rider.id, status=STATUS_COMPLETED)
        .order_by(ServiceRequest.completed_at.desc(), ServiceRequest.id.desc())
        .paginate(page=request.args.get("page", 1, type=int), per_page=20, error_out=False)
    )
    earnings = (
        db.session.query(func.coalesce(func.sum(RiderEarning.amount), 0))
        .filter(RiderEarning.rider_id == rider.id)
        .scalar()
    )
    return render_template("rider/jobs.html", active=active, pagination=pagination, earnings=earnings)


@bp.route("/jobs/<int:request_id>")
@role_required(ROLE_RIDER)
def job_detail(request_id):
    req = get_own_job_or_404(request_id)
    return render_template(
        "rider/job_detail.html",
        req=req,
        next_statuses=next_statuses(req),
        labels=RIDER_ACTION_LABELS,
        is_active=req.status in ACTIVE_STATUSES,
        can_release=req.status in RIDER_RELEASABLE,
        release_reasons=RELEASE_REASONS,
        show_payment=req.status == STATUS_COMPLETED,
        method_labels={"cash": "Cash", "gcash": "GCash"},
        payment_labels={"unpaid": "Unpaid", "reported": "Reported", "confirmed": "Confirmed"},
    )


@bp.route("/jobs/<int:request_id>/status", methods=["POST"])
@role_required(ROLE_RIDER)
def update_status(request_id):
    req = get_own_job_or_404(request_id)
    ok, message = advance_status(req, current_user.rider_profile, request.form.get("status", ""))
    flash(message, "success" if ok else "error")
    return redirect(url_for("rider.job_detail", request_id=request_id))


@bp.route("/jobs/<int:request_id>/release", methods=["POST"])
@role_required(ROLE_RIDER)
def release(request_id):
    req = get_own_job_or_404(request_id)
    ok, message = release_job(req, current_user.rider_profile, request.form.get("reason", ""))
    flash(message, "info" if ok else "error")
    if ok:
        return redirect(url_for("rider.available_requests"))
    return redirect(url_for("rider.job_detail", request_id=request_id))


@bp.route("/location", methods=["POST"])
@role_required(ROLE_RIDER)
@limiter.limit("30 per minute")
def update_location():
    data = request.get_json(silent=True) or {}
    try:
        lat = float(data["lat"])
        lng = float(data["lng"])
    except (KeyError, TypeError, ValueError):
        return jsonify(error="lat and lng must be numbers"), 400
    # Written so NaN and infinity are rejected too
    if not (-90 <= lat <= 90 and -180 <= lng <= 180):
        return jsonify(error="coordinates out of range"), 400

    ok, message = save_rider_location(current_user.rider_profile, lat, lng)
    if not ok:
        return jsonify(error=message), 409
    return jsonify(ok=True)


@bp.route("/gcash", methods=["GET", "POST"])
@role_required(ROLE_RIDER)
def gcash_settings():
    rider = current_user.rider_profile
    form = GCashForm(obj=rider)
    if form.validate_on_submit():
        uploaded = form.qr_image.data
        if uploaded and getattr(uploaded, "filename", ""):
            ext = os.path.splitext(uploaded.filename)[1].lower()
            if ext not in (".png", ".jpg", ".jpeg", ".webp"):
                flash("Upload a PNG, JPG, or WEBP image.", "error")
                return render_template("rider/gcash.html", rider=rider, form=form), 400
            filename = f"{rider.id}_{uuid.uuid4().hex}{ext}"
            uploaded.save(os.path.join(current_app.config["GCASH_UPLOAD_FOLDER"], filename))
            if rider.gcash_qr_file:
                old = os.path.join(current_app.config["GCASH_UPLOAD_FOLDER"], rider.gcash_qr_file)
                if os.path.isfile(old):
                    os.remove(old)
            rider.gcash_qr_file = filename
        rider.gcash_name = (form.gcash_name.data or "").strip() or None
        db.session.commit()
        flash("GCash settings saved.", "success")
        return redirect(url_for("rider.gcash_settings"))
    status = 400 if request.method == "POST" else 200
    return render_template("rider/gcash.html", rider=rider, form=form), status


@bp.route("/gcash/qr")
@role_required(ROLE_RIDER)
def gcash_qr_image():
    rider = current_user.rider_profile
    if not rider.gcash_qr_file:
        abort(404)
    return send_from_directory(current_app.config["GCASH_UPLOAD_FOLDER"], rider.gcash_qr_file)


@bp.route("/gcash/remove", methods=["POST"])
@role_required(ROLE_RIDER)
def gcash_remove():
    rider = current_user.rider_profile
    if rider.gcash_qr_file:
        path = os.path.join(current_app.config["GCASH_UPLOAD_FOLDER"], rider.gcash_qr_file)
        if os.path.isfile(path):
            os.remove(path)
        rider.gcash_qr_file = None
        db.session.commit()
    flash("GCash QR removed.", "info")
    return redirect(url_for("rider.gcash_settings"))


@bp.route("/jobs/<int:request_id>/payment", methods=["POST"])
@role_required(ROLE_RIDER)
def update_payment(request_id):
    req = get_own_job_or_404(request_id)
    action = request.form.get("action")
    if action == "confirm":
        req.payment_status = "confirmed"
    elif action == "not_received":
        req.payment_status = "unpaid"
    else:
        abort(400)
    db.session.commit()
    flash("Payment status updated.", "success")
    return redirect(url_for("rider.job_detail", request_id=req.id))