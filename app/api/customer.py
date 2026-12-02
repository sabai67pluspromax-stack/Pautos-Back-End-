from datetime import timezone

from flask import g, jsonify, request
from werkzeug.datastructures import MultiDict

from ..constants import ROLE_CUSTOMER, STATUS_PENDING
from ..extensions import db
from ..forms import NewRequestForm
from ..models import RequestStatusHistory, ServiceCategory, ServiceRequest
from ..services import customer_cancel_request
from . import api_login_required, bp, jerr


def _request_json(req):
    created_at = req.created_at
    if created_at.tzinfo is None:
        created_at = created_at.replace(tzinfo=timezone.utc)
    return {
        "id": req.id,
        "category": {"id": req.category.id, "name": req.category.name},
        "status": req.status,
        "status_label": req.status.replace("_", " ").title(),
        "pickup_address": req.pickup_address,
        "dropoff_address": req.dropoff_address,
        "instructions": req.instructions,
        "item_budget": float(req.item_budget) if req.item_budget is not None else None,
        "service_fee": float(req.service_fee),
        "created_at": created_at.isoformat(),
    }


@bp.get("/customer/categories")
@api_login_required(ROLE_CUSTOMER)
def customer_categories():
    categories = (
        ServiceCategory.query.filter_by(is_active=True)
        .order_by(ServiceCategory.sort_order, ServiceCategory.id)
        .all()
    )
    return jsonify(
        categories=[
            {
                "id": category.id,
                "name": category.name,
                "description": category.description,
                "base_fee": float(category.base_fee),
                "requires_purchase": category.requires_purchase,
            }
            for category in categories
        ]
    )


@bp.get("/customer/requests")
@api_login_required(ROLE_CUSTOMER)
def customer_requests():
    profile = g.api_user.customer_profile
    if profile is None:
        return jerr("Customer profile is not available.", 409)

    requests_for_customer = (
        ServiceRequest.query.filter_by(customer_id=profile.id)
        .order_by(ServiceRequest.created_at.desc(), ServiceRequest.id.desc())
        .all()
    )
    return jsonify(requests=[_request_json(req) for req in requests_for_customer])


@bp.post("/customer/requests")
@api_login_required(ROLE_CUSTOMER)
def create_customer_request():
    payload = request.get_json(silent=True)
    if not isinstance(payload, dict):
        return jerr("Send a JSON body.", 400)

    form_fields = (
        "category_id",
        "instructions",
        "pickup_address",
        "dropoff_address",
        "item_budget",
        "pickup_lat",
        "pickup_lng",
        "dropoff_lat",
        "dropoff_lng",
    )
    form_data = MultiDict(
        {key: str(payload[key]) for key in form_fields if payload.get(key) is not None}
    )
    form = NewRequestForm(formdata=form_data, meta={"csrf": False})
    if not form.validate():
        return jerr("Please fix the highlighted fields.", 422, fields=form.errors)

    profile = g.api_user.customer_profile
    if profile is None:
        return jerr("Customer profile is not available.", 409)

    category = form.selected_category()
    if category is None:
        return jerr("Choose an available service category.", 422)

    req = ServiceRequest(
        customer_id=profile.id,
        category_id=category.id,
        instructions=form.instructions.data.strip(),
        pickup_address=form.pickup_address.data.strip(),
        dropoff_address=form.dropoff_address.data.strip(),
        pickup_lat=form.pickup_lat.data,
        pickup_lng=form.pickup_lng.data,
        dropoff_lat=form.dropoff_lat.data,
        dropoff_lng=form.dropoff_lng.data,
        item_budget=form.item_budget.data,
        service_fee=category.base_fee,
        status=STATUS_PENDING,
    )
    req.history.append(
        RequestStatusHistory(
            status=STATUS_PENDING,
            changed_by_id=g.api_user.id,
            note="Request created",
        )
    )
    db.session.add(req)
    db.session.commit()
    return jsonify(request=_request_json(req)), 201


@bp.post("/customer/requests/<int:request_id>/cancel")
@api_login_required(ROLE_CUSTOMER)
def cancel_customer_request(request_id):
    profile = g.api_user.customer_profile
    if profile is None:
        return jerr("Customer profile is not available.", 409)

    req = ServiceRequest.query.filter_by(
        id=request_id,
        customer_id=profile.id,
    ).first()
    if req is None:
        return jerr("Request not found.", 404)

    ok, message = customer_cancel_request(req, g.api_user)
    if not ok:
        return jerr(message, 409)
    return jsonify(message=message)
