import unittest

from app import create_app
from app.api import issue_token
from app.constants import AVAILABILITY_AVAILABLE, VERIFICATION_APPROVED
from app.extensions import db
from app.models import (
    CustomerProfile,
    RiderProfile,
    ServiceCategory,
    ServiceRequest,
    User,
)
from app.seed import seed_categories
from config import TestConfig


class MobileCustomerApiTest(unittest.TestCase):
    def setUp(self):
        self.app = create_app(TestConfig)
        self.client = self.app.test_client()
        with self.app.app_context():
            db.drop_all()
            db.create_all()
            seed_categories()
            user = User(email="customer@example.com", role="customer")
            user.set_password("Passw0rd!")
            user.customer_profile = CustomerProfile(
                full_name="Test Customer",
                phone="+639171234567",
            )
            db.session.add(user)
            db.session.commit()
            self.authorization = {
                "Authorization": f"Bearer {issue_token(user, 'test')}"
            }
            rider_user = User(email="rider@example.com", role="rider")
            rider_user.set_password("Passw0rd!")
            rider_user.rider_profile = RiderProfile(
                full_name="Test Rider",
                phone="+639171234568",
                vehicle_type="motorcycle",
                availability_status=AVAILABILITY_AVAILABLE,
                verification_status=VERIFICATION_APPROVED,
            )
            db.session.add(rider_user)
            db.session.commit()
            self.rider_authorization = {
                "Authorization": f"Bearer {issue_token(rider_user, 'test')}"
            }

    def tearDown(self):
        with self.app.app_context():
            db.session.remove()
            db.drop_all()

    def _category_id(self, name):
        with self.app.app_context():
            return ServiceCategory.query.filter_by(name=name).one().id

    def _request_payload(self, category_id, **extra):
        return {
            "category_id": category_id,
            "instructions": "Pick up two water containers",
            "pickup_address": "Store, Main Street",
            "dropoff_address": "12 Example Street",
            **extra,
        }

    def test_customer_can_load_categories_and_create_and_list_request(self):
        categories = self.client.get(
            "/api/v1/customer/categories",
            headers=self.authorization,
        )
        self.assertEqual(categories.status_code, 200)
        self.assertTrue(categories.json["categories"])

        water_id = self._category_id("Water Delivery")
        created = self.client.post(
            "/api/v1/customer/requests",
            json=self._request_payload(water_id, item_budget="250.00"),
            headers=self.authorization,
        )
        self.assertEqual(created.status_code, 201)
        self.assertEqual(created.json["request"]["service_fee"], 50.0)
        request_id = created.json["request"]["id"]

        listed = self.client.get(
            "/api/v1/customer/requests",
            headers=self.authorization,
        )
        self.assertEqual(listed.status_code, 200)
        self.assertEqual(
            [item["id"] for item in listed.json["requests"]],
            [request_id],
        )

    def test_purchase_service_requires_budget(self):
        water_id = self._category_id("Water Delivery")
        response = self.client.post(
            "/api/v1/customer/requests",
            json=self._request_payload(water_id),
            headers=self.authorization,
        )
        self.assertEqual(response.status_code, 422)
        self.assertIn("item_budget", response.json["fields"])

    def test_customer_requests_require_authentication(self):
        response = self.client.get("/api/v1/customer/requests")
        self.assertEqual(response.status_code, 401)

    def test_customer_can_cancel_pending_request(self):
        category_id = self._category_id("Other Errand")
        created = self.client.post(
            "/api/v1/customer/requests",
            json=self._request_payload(category_id),
            headers=self.authorization,
        )
        request_id = created.json["request"]["id"]

        cancelled = self.client.post(
            f"/api/v1/customer/requests/{request_id}/cancel",
            headers=self.authorization,
        )

        self.assertEqual(cancelled.status_code, 200)
        listed = self.client.get(
            "/api/v1/customer/requests",
            headers=self.authorization,
        )
        self.assertEqual(listed.json["requests"][0]["status"], "cancelled")

    def test_customer_cannot_cancel_after_rider_accepts_request(self):
        category_id = self._category_id("Other Errand")
        created = self.client.post(
            "/api/v1/customer/requests",
            json=self._request_payload(category_id),
            headers=self.authorization,
        )
        request_id = created.json["request"]["id"]
        accepted = self.client.post(
            f"/api/v1/rider/requests/{request_id}/accept",
            headers=self.rider_authorization,
        )
        self.assertEqual(accepted.status_code, 200)

        cancelled = self.client.post(
            f"/api/v1/customer/requests/{request_id}/cancel",
            headers=self.authorization,
        )

        self.assertEqual(cancelled.status_code, 409)
        listed = self.client.get(
            "/api/v1/customer/requests",
            headers=self.authorization,
        )
        self.assertEqual(listed.json["requests"][0]["status"], "accepted")

    def test_customer_cannot_cancel_another_customers_request(self):
        category_id = self._category_id("Other Errand")
        created = self.client.post(
            "/api/v1/customer/requests",
            json=self._request_payload(category_id),
            headers=self.authorization,
        )
        request_id = created.json["request"]["id"]

        with self.app.app_context():
            other_user = User(email="other@example.com", role="customer")
            other_user.set_password("Passw0rd!")
            other_user.customer_profile = CustomerProfile(
                full_name="Other Customer",
                phone="+639171234569",
            )
            db.session.add(other_user)
            db.session.commit()
            other_authorization = {
                "Authorization": f"Bearer {issue_token(other_user, 'test')}"
            }

        response = self.client.post(
            f"/api/v1/customer/requests/{request_id}/cancel",
            headers=other_authorization,
        )

        self.assertEqual(response.status_code, 404)

    def test_rider_can_accept_and_advance_a_job(self):
        with self.app.app_context():
            customer = User.query.filter_by(email="customer@example.com").one()
            category = ServiceCategory.query.filter_by(name="Other Errand").one()
            job = ServiceRequest(
                customer_id=customer.customer_profile.id,
                category_id=category.id,
                instructions="Pick up a small parcel",
                pickup_address="Store, Main Street",
                dropoff_address="12 Example Street",
                service_fee=category.base_fee,
            )
            db.session.add(job)
            db.session.commit()
            request_id = job.id

        available = self.client.get(
            "/api/v1/rider/requests",
            headers=self.rider_authorization,
        )
        self.assertEqual(available.status_code, 200)
        self.assertEqual(
            [item["id"] for item in available.json["requests"]],
            [request_id],
        )

        accepted = self.client.post(
            f"/api/v1/rider/requests/{request_id}/accept",
            headers=self.rider_authorization,
        )
        self.assertEqual(accepted.status_code, 200)
        self.assertEqual(accepted.json["job"]["status"], "accepted")

        for status in ("picked_up", "in_transit", "completed"):
            updated = self.client.post(
                f"/api/v1/rider/jobs/{request_id}/status",
                json={"status": status},
                headers=self.rider_authorization,
            )
            self.assertEqual(updated.status_code, 200)
            self.assertEqual(updated.json["job"]["status"], status)

        jobs = self.client.get(
            "/api/v1/rider/jobs",
            headers=self.rider_authorization,
        )
        self.assertEqual(jobs.status_code, 200)
        self.assertEqual(len(jobs.json["jobs"]), 1)
        self.assertEqual(jobs.json["earnings"], 70.0)


if __name__ == "__main__":
    unittest.main()
