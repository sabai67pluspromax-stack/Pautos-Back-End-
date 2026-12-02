from datetime import timezone

from flask import g, jsonify, request
from sqlalchemy import func

from ..constants import ACTIVE_STATUSES, ROLE_RIDER, STATUS_PENDING
from ..extensions import db
from ..models import RiderDecline, RiderEarning, ServiceRequest
from ..services import (
    accept_request,
    active_job_for,
    advance_status,
    decline_request,
    next_statuses,
    set_availability,
)
from . import api_login_required, bp, jerr

_STATUS_LABELS = {
    "pending": "Pending",
    "accepted": "Accepted",
    "picked_up": "Picked Up",
    "in_transit": "In Transit",
    "completed": "Completed",
    "cancelled": "Cancelled",
}


def _job_json(job, include_customer=False):
    created_at = job.created_at
    if created_at.tzinfo is None:
        created_at = created_at.replace(tzinfo=timezone.utc)
    result = {
        "id": job.id,
        "category": {"id": job.category.id, "name": job.category.name},
        "status": job.status,
        "status_label": _STATUS_LABELS.get(
            job.status, job.status.replace("_", " ").title()
        ),
        "pickup_address": job.pickup_address,
        "dropoff_address": job.dropoff_address,
        "instructions": job.instructions,
        "item_budget": float(job.item_budget) if job.item_budget is not None else None,
        "service_fee": float(job.service_fee),
        "created_at": created_at.isoformat(),
    }
    if include_customer:
        result["customer"] = {
            "name": job.customer.full_name,
            "phone": job.customer.phone,
        }
        result["payment_status"] = job.payment_status
        result["payment_method"] = job.payment_method
    return result


def _rider_for_request():
    rider = g.api_user.rider_profile
    if rider is None:
        return None
    return rider


@bp.get("/rider/requests")
@api_login_required(ROLE_RIDER)
def available_rider_requests():
    rider = _rider_for_request()
    if rider is None:
        return jerr("Rider profile is not available.", 409)

    declined = db.select(RiderDecline.request_id).where(
        RiderDecline.rider_id == rider.id
    )
    available = (
        ServiceRequest.query.filter(
            ServiceRequest.status == STATUS_PENDING,
            ServiceRequest.id.not_in(declined),
        )
        .order_by(ServiceRequest.created_at.asc(), ServiceRequest.id.asc())
        .all()
    )
    active_job = active_job_for(rider)
    can_accept = (
        rider.verification_status == "approved"
        and rider.availability_status == "available"
        and active_job is None
    )
    return jsonify(
        availability=rider.availability_status,
        verification=rider.verification_status,
        can_accept=can_accept,
        requests=[_job_json(job) for job in available],
    )


@bp.get("/rider/jobs")
@api_login_required(ROLE_RIDER)
def rider_jobs():
    rider = _rider_for_request()
    if rider is None:
        return jerr("Rider profile is not available.", 409)

    jobs = (
        ServiceRequest.query.filter_by(rider_id=rider.id)
        .order_by(ServiceRequest.created_at.desc(), ServiceRequest.id.desc())
        .all()
    )
    active_job = next((job for job in jobs if job.status in ACTIVE_STATUSES), None)
    earnings = (
        db.session.query(func.coalesce(func.sum(RiderEarning.amount), 0))
        .filter(RiderEarning.rider_id == rider.id)
        .scalar()
    )
    return jsonify(
        availability=rider.availability_status,
        active_job_id=active_job.id if active_job else None,
        earnings=float(earnings),
        jobs=[
            {
                **_job_json(job, include_customer=True),
                "next_statuses": [
                    {
                        "status": status,
                        "label": {
                            "picked_up": "Mark picked up",
                            "in_transit": "Mark in transit",
                            "completed": "Mark completed",
                        }.get(status, _STATUS_LABELS.get(status, status.title())),
                    }
                    for status in next_statuses(job)
                ],
            }
            for job in jobs
        ],
    )


@bp.post("/rider/availability")
@api_login_required(ROLE_RIDER)
def update_rider_availability():
    rider = _rider_for_request()
    if rider is None:
        return jerr("Rider profile is not available.", 409)
    payload = request.get_json(silent=True)
    if not isinstance(payload, dict) or not isinstance(payload.get("availability"), str):
        return jerr("Choose an availability status.", 400)

    ok, message = set_availability(rider, payload["availability"])
    if not ok:
        return jerr(message, 409)
    return jsonify(availability=rider.availability_status)


@bp.post("/rider/requests/<int:request_id>/accept")
@api_login_required(ROLE_RIDER)
def accept_rider_request(request_id):
    rider = _rider_for_request()
    if rider is None:
        return jerr("Rider profile is not available.", 409)
    ok, message = accept_request(request_id, rider)
    if not ok:
        return jerr(message, 409)
    job = db.session.get(ServiceRequest, request_id)
    return jsonify(message=message, job=_job_json(job, include_customer=True))


@bp.post("/rider/requests/<int:request_id>/decline")
@api_login_required(ROLE_RIDER)
def decline_rider_request(request_id):
    rider = _rider_for_request()
    if rider is None:
        return jerr("Rider profile is not available.", 409)
    ok, message = decline_request(request_id, rider)
    if not ok:
        return jerr(message, 409)
    return jsonify(message=message)


@bp.post("/rider/jobs/<int:request_id>/status")
@api_login_required(ROLE_RIDER)
def update_rider_job_status(request_id):
    rider = _rider_for_request()
    if rider is None:
        return jerr("Rider profile is not available.", 409)
    job = db.session.get(ServiceRequest, request_id)
    if job is None or job.rider_id != rider.id:
        return jerr("Job not found.", 404)

    payload = request.get_json(silent=True)
    if not isinstance(payload, dict) or not isinstance(payload.get("status"), str):
        return jerr("Choose a valid job status.", 400)
    ok, message = advance_status(job, rider, payload["status"])
    if not ok:
        return jerr(message, 409)
    updated_job = db.session.get(ServiceRequest, request_id)
    return jsonify(message=message, job=_job_json(updated_job, include_customer=True))
