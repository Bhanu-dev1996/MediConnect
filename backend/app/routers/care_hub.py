from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user, record_audit
from app.db.database import get_db
from app.db.models import (
    PaymentInvoiceRecord,
    PrescriptionRecord,
    Profile,
)
from app.schemas.models import (
    PaymentCheckoutCreate,
    PaymentInvoiceOut,
    PrescriptionOut,
)

router = APIRouter(tags=["Phase 3: Prescriptions & Payments"])


def _rx_out(rec: PrescriptionRecord) -> PrescriptionOut:
    return PrescriptionOut(
        id=rec.id,
        patient_id=rec.user_id,
        doctor_name=rec.doctor_name,
        medication_name=rec.medication_name,
        dosage=rec.dosage,
        frequency=rec.frequency,
        instructions=rec.instructions,
        refills_remaining=rec.refills_remaining,
        status=rec.status,
        issued_date=rec.issued_date,
        expiry_date=rec.expiry_date,
    )


def _invoice_out(rec: PaymentInvoiceRecord) -> PaymentInvoiceOut:
    return PaymentInvoiceOut(
        id=rec.id,
        patient_id=rec.user_id,
        appointment_id=rec.appointment_id,
        title=rec.title,
        doctor_name=rec.doctor_name,
        amount=rec.amount,
        method=rec.method,
        status=rec.status,
        issued_at=rec.issued_at,
        method_detail=rec.method_detail,
    )


@router.get("/prescriptions", response_model=list[PrescriptionOut])
async def list_prescriptions(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[PrescriptionOut]:
    rows = (
        await db.scalars(
            select(PrescriptionRecord)
            .where(PrescriptionRecord.user_id == current_user.id)
            .order_by(PrescriptionRecord.issued_date.desc())
        )
    ).all()
    return [_rx_out(r) for r in rows]


@router.post("/prescriptions/{prescription_id}/refill", response_model=PrescriptionOut)
async def request_refill(
    prescription_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PrescriptionOut:
    rec = await db.scalar(
        select(PrescriptionRecord).where(
            PrescriptionRecord.id == prescription_id,
            PrescriptionRecord.user_id == current_user.id,
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Prescription not found.",
        )
    if rec.refills_remaining <= 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No refills remaining on this prescription.",
        )
    rec.refills_remaining -= 1
    rec.status = "refill_requested"
    await db.commit()
    await db.refresh(rec)
    return _rx_out(rec)


@router.get("/payments/invoices", response_model=list[PaymentInvoiceOut])
async def list_invoices(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[PaymentInvoiceOut]:
    rows = (
        await db.scalars(
            select(PaymentInvoiceRecord)
            .where(PaymentInvoiceRecord.user_id == current_user.id)
            .order_by(PaymentInvoiceRecord.issued_at.desc())
        )
    ).all()
    return [_invoice_out(r) for r in rows]


@router.post(
    "/payments/checkout",
    response_model=PaymentInvoiceOut,
    status_code=status.HTTP_201_CREATED,
)
async def process_checkout(
    payload: PaymentCheckoutCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PaymentInvoiceOut:
    rec = PaymentInvoiceRecord(
        id=f"inv-{uuid4().hex[:8]}",
        user_id=current_user.id,
        appointment_id=payload.appointment_id,
        title=payload.title.strip(),
        doctor_name=payload.doctor_name.strip(),
        amount=payload.amount,
        method=payload.method,
        status="paid",
        method_detail=(payload.method_detail or "").strip() or None,
    )
    db.add(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="payments.checkout",
        resource_type="payment_invoice",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _invoice_out(rec)
