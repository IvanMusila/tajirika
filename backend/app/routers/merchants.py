from datetime import datetime

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Merchant, Transaction
from app.schemas import MerchantOut, MerchantUpdateRequest
from app.routers.users import get_user_or_404

router = APIRouter()

VALID_CATEGORIES = {"necessity", "convenience", "social", "aspirational", "invisible"}


@router.get("", response_model=list[MerchantOut])
def list_merchants(
    device_token: str,
    limit: int = Query(200, ge=1, le=1000),
    db: Session = Depends(get_db),
):
    """
    Every merchant the user has paid (debits with a merchant id), most used
    first. Category is the user's saved label if any, else the most common
    category on that merchant's transactions.
    """
    user = get_user_or_404(device_token, db)

    agg = (db.query(
                Transaction.merchant_id,
                func.max(Transaction.merchant_name),
                func.count(Transaction.id),
                func.sum(Transaction.amount),
                func.max(Transaction.timestamp),
            )
             .filter(Transaction.user_id == user.id,
                     Transaction.is_debit.is_(True),
                     Transaction.merchant_id != "")
             .group_by(Transaction.merchant_id)
             .order_by(func.count(Transaction.id).desc())
             .limit(limit)
             .all())
    ids = [a[0] for a in agg]

    # Most common category per merchant
    cat_rows = (db.query(Transaction.merchant_id, Transaction.category,
                         func.count(Transaction.id))
                  .filter(Transaction.user_id == user.id,
                          Transaction.merchant_id.in_(ids))
                  .group_by(Transaction.merchant_id, Transaction.category)
                  .all())
    top_cat: dict[str, tuple[str, int]] = {}
    for mid, cat, n in cat_rows:
        if mid not in top_cat or n > top_cat[mid][1]:
            top_cat[mid] = (cat, n)

    saved = {m.merchant_id: m for m in
             db.query(Merchant).filter(Merchant.user_id == user.id,
                                       Merchant.merchant_id.in_(ids)).all()}

    return [
        MerchantOut(
            merchant_id=mid,
            merchant_name=name or mid,
            category=saved[mid].category if mid in saved else top_cat.get(mid, ("review", 0))[0],
            tx_count=count,
            total_amount=round(float(total or 0), 2),
            last_seen=last,
            saved=mid in saved,
        )
        for mid, name, count, total, last in agg
    ]


@router.patch("/{merchant_id}", response_model=MerchantOut)
def update_merchant(merchant_id: str, req: MerchantUpdateRequest,
                    db: Session = Depends(get_db)):
    """
    Save a category for a merchant. Relabels all of that merchant's
    transactions and remembers it for future syncs.
    """
    if req.category not in VALID_CATEGORIES:
        raise HTTPException(status_code=422, detail=f"Unknown category '{req.category}'")
    user = get_user_or_404(req.device_token, db)

    txq = db.query(Transaction).filter(Transaction.user_id == user.id,
                                       Transaction.merchant_id == merchant_id)
    stats = txq.with_entities(func.count(Transaction.id), func.sum(Transaction.amount),
                              func.max(Transaction.timestamp),
                              func.max(Transaction.merchant_name)).one()
    count, total, last, name = stats
    if not count:
        raise HTTPException(status_code=404, detail="Merchant not found")

    txq.update({Transaction.category: req.category,
                Transaction.label_source: "user_label",
                Transaction.confidence_score: 1.0},
               synchronize_session=False)

    mem = db.query(Merchant).filter_by(user_id=user.id, merchant_id=merchant_id).first()
    if mem:
        mem.category = req.category
    else:
        db.add(Merchant(user_id=user.id, merchant_id=merchant_id,
                        merchant_name=name or "", category=req.category,
                        tx_count=count, total_amount=float(total or 0),
                        last_seen=last or datetime.utcnow()))
    db.commit()

    return MerchantOut(merchant_id=merchant_id, merchant_name=name or merchant_id,
                       category=req.category, tx_count=count,
                       total_amount=round(float(total or 0), 2),
                       last_seen=last, saved=True)


@router.delete("/{merchant_id}", status_code=204)
def forget_merchant(merchant_id: str, device_token: str, db: Session = Depends(get_db)):
    """Forget a saved label. Existing transactions keep their category;
    new ones from this merchant go back to automatic categorisation."""
    user = get_user_or_404(device_token, db)
    m = db.query(Merchant).filter_by(user_id=user.id, merchant_id=merchant_id).first()
    if not m:
        raise HTTPException(status_code=404, detail="No saved label for this merchant")
    db.delete(m)
    db.commit()
