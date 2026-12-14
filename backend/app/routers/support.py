from datetime import datetime, timedelta, timezone
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
import jwt
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user, record_audit
from app.core.security import decode_token
from app.db.database import get_db
from app.db.models import (
    AppFeedbackRecord,
    HelpArticleFeedbackRecord,
    HelpArticleRecord,
    HelpCategoryRecord,
    HelpFaqFeedbackRecord,
    HelpFaqRecord,
    Profile,
    SupportTicketActivityRecord,
    SupportTicketMessageRecord,
    SupportTicketRecord,
)
from app.schemas.models import (
    AppFeedbackCreateRequest,
    AppFeedbackOut,
    ArticleFeedbackOut,
    ArticleFeedbackRequest,
    FaqFeedbackOut,
    FaqFeedbackRequest,
    FaqItemOut,
    HelpArticleOut,
    HelpCategoryOut,
    HelpHomeOut,
    HelpSearchOut,
    SupportTicketActivityOut,
    SupportTicketCreate,
    SupportTicketDetailOut,
    SupportTicketMessageCreate,
    SupportTicketMessageOut,
    SupportTicketOut,
    SupportTicketPatchRequest,
    SupportTicketsSummaryOut,
)

router = APIRouter(prefix="/support", tags=["Phase 3: Help Centre, Support & Feedback"])

_optional_bearer = HTTPBearer(auto_error=False)


async def _optional_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_optional_bearer),
    db: AsyncSession = Depends(get_db),
) -> Profile | None:
    if credentials is None or not credentials.credentials:
        return None
    try:
        payload = decode_token(credentials.credentials)
    except jwt.PyJWTError:
        return None
    user_id = payload.get("sub")
    if not user_id:
        return None
    return await db.get(Profile, str(user_id))


def _localize_category(cat: HelpCategoryRecord, lang: str) -> tuple[str, str]:
    if lang in ("te", "hi"):
        tr = (cat.translations or {}).get(lang)
        if isinstance(tr, dict):
            return (
                str(tr.get("title") or cat.title),
                str(tr.get("subtitle") or cat.subtitle),
            )
    return cat.title, cat.subtitle


def _faq_to_out(
    faq: HelpFaqRecord,
    *,
    helpful: bool | None = None,
) -> FaqItemOut:
    te = (faq.translations or {}).get("te") or {}
    hi = (faq.translations or {}).get("hi") or {}
    return FaqItemOut(
        id=faq.id,
        category=faq.topic_label,
        question=faq.question,
        answer=faq.answer,
        topic_id=faq.category_id,
        topic_label=faq.topic_label,
        question_te=te.get("question") if isinstance(te, dict) else None,
        answer_te=te.get("answer") if isinstance(te, dict) else None,
        question_hi=hi.get("question") if isinstance(hi, dict) else None,
        answer_hi=hi.get("answer") if isinstance(hi, dict) else None,
        is_popular=faq.is_popular,
        helpful=helpful,
    )


def _article_to_out(
    art: HelpArticleRecord,
    *,
    user_feedback: dict | None = None,
) -> HelpArticleOut:
    return HelpArticleOut(
        id=art.id,
        slug=art.slug,
        category_id=art.category_id,
        topic_label=art.topic_label,
        title=art.title,
        summary=art.summary,
        body=art.body,
        read_time=art.read_time,
        updated_label=art.updated_label,
        content_json=art.content_json or {},
        is_popular=art.is_popular,
        user_feedback=user_feedback,
    )


def _ticket_to_out(t: SupportTicketRecord) -> SupportTicketOut:
    return SupportTicketOut(
        id=t.id,
        subject=t.subject,
        category=t.category,
        message=t.message,
        created_at=t.created_at,
        ticket_ref=t.ticket_ref or t.id,
        issue_type=t.issue_type,
        status=t.status,
        last_snippet=t.last_snippet,
        unread_replies=t.unread_replies,
        attachment_count=t.attachment_count,
        updated_at=t.updated_at,
    )


# ---------------- Help Centre Knowledge Base ----------------


@router.get("/categories", response_model=list[HelpCategoryOut])
async def list_help_categories(
    lang: str = Query(default="en"),
    db: AsyncSession = Depends(get_db),
) -> list[HelpCategoryOut]:
    cats = (
        await db.scalars(
            select(HelpCategoryRecord).order_by(HelpCategoryRecord.sort_order.asc())
        )
    ).all()
    counts_rows = (
        await db.execute(
            select(HelpArticleRecord.category_id, func.count(HelpArticleRecord.id)).group_by(
                HelpArticleRecord.category_id
            )
        )
    ).all()
    counts = {cid: int(cnt) for cid, cnt in counts_rows}

    out: list[HelpCategoryOut] = []
    for c in cats:
        title, subtitle = _localize_category(c, lang)
        out.append(
            HelpCategoryOut(
                id=c.id,
                slug=c.slug,
                title=title,
                subtitle=subtitle,
                icon_name=c.icon_name,
                article_count=counts.get(c.id, 0),
            )
        )
    return out


@router.get("/home", response_model=HelpHomeOut)
async def get_support_home(
    lang: str = Query(default="en"),
    current_user: Profile | None = Depends(_optional_current_user),
    db: AsyncSession = Depends(get_db),
) -> HelpHomeOut:
    cats = await list_help_categories(lang=lang, db=db)
    articles = (
        await db.scalars(
            select(HelpArticleRecord)
            .where(HelpArticleRecord.is_popular.is_(True))
            .order_by(HelpArticleRecord.sort_order.asc())
        )
    ).all()
    faqs = (
        await db.scalars(
            select(HelpFaqRecord)
            .where(HelpFaqRecord.is_popular.is_(True))
            .order_by(HelpFaqRecord.sort_order.asc())
        )
    ).all()

    faq_fb_map: dict[str, bool] = {}
    open_tickets_count = 0
    if current_user is not None:
        fb_rows = (
            await db.scalars(
                select(HelpFaqFeedbackRecord).where(
                    HelpFaqFeedbackRecord.user_id == current_user.id
                )
            )
        ).all()
        faq_fb_map = {r.faq_id: r.helpful for r in fb_rows}
        open_tickets_count = int(
            (
                await db.scalar(
                    select(func.count(SupportTicketRecord.id)).where(
                        SupportTicketRecord.user_id == current_user.id,
                        SupportTicketRecord.status.in_(["Open", "In Progress", "Awaiting You"]),
                    )
                )
            )
            or 0
        )

    return HelpHomeOut(
        categories=cats,
        popular_articles=[_article_to_out(a) for a in articles],
        popular_faqs=[_faq_to_out(f, helpful=faq_fb_map.get(f.id)) for f in faqs],
        open_tickets_count=open_tickets_count,
    )


@router.get("/faqs", response_model=list[FaqItemOut])
async def list_faqs(
    category: str | None = Query(default=None),
    q: str | None = Query(default=None),
    current_user: Profile | None = Depends(_optional_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[FaqItemOut]:
    stmt = select(HelpFaqRecord).order_by(HelpFaqRecord.sort_order.asc())
    if category and category != "all":
        stmt = stmt.where(
            (HelpFaqRecord.category_id == category) | (HelpFaqRecord.topic_label == category)
        )
    rows = (await db.scalars(stmt)).all()

    if q and q.strip():
        needle = q.strip().lower()
        rows = [
            f
            for f in rows
            if needle in f.question.lower()
            or needle in f.answer.lower()
            or needle in f.topic_label.lower()
        ]

    fb_map: dict[str, bool] = {}
    if current_user is not None:
        fbs = (
            await db.scalars(
                select(HelpFaqFeedbackRecord).where(
                    HelpFaqFeedbackRecord.user_id == current_user.id
                )
            )
        ).all()
        fb_map = {r.faq_id: r.helpful for r in fbs}

    return [_faq_to_out(f, helpful=fb_map.get(f.id)) for f in rows]


@router.get("/articles", response_model=list[HelpArticleOut])
async def list_help_articles(
    category: str | None = Query(default=None),
    db: AsyncSession = Depends(get_db),
) -> list[HelpArticleOut]:
    stmt = select(HelpArticleRecord).order_by(HelpArticleRecord.sort_order.asc())
    if category and category != "all":
        stmt = stmt.where(HelpArticleRecord.category_id == category)
    rows = (await db.scalars(stmt)).all()
    return [_article_to_out(a) for a in rows]


@router.get("/articles/{slug_or_id}", response_model=HelpArticleOut)
async def get_help_article(
    slug_or_id: str,
    current_user: Profile | None = Depends(_optional_current_user),
    db: AsyncSession = Depends(get_db),
) -> HelpArticleOut:
    art = await db.scalar(
        select(HelpArticleRecord).where(
            (HelpArticleRecord.slug == slug_or_id) | (HelpArticleRecord.id == slug_or_id)
        )
    )
    if art is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Help article not found.")

    fb_payload: dict | None = None
    if current_user is not None:
        fb = await db.scalar(
            select(HelpArticleFeedbackRecord).where(
                HelpArticleFeedbackRecord.article_id == art.id,
                HelpArticleFeedbackRecord.user_id == current_user.id,
            )
        )
        if fb is not None:
            fb_payload = {
                "helpful": fb.helpful,
                "reasons": fb.reasons,
                "comment": fb.comment,
                "updatedAt": fb.updated_at.isoformat(),
            }
    return _article_to_out(art, user_feedback=fb_payload)


@router.get("/search", response_model=HelpSearchOut)
async def search_help_centre(
    q: str = Query(default=""),
    category: str | None = Query(default=None),
    current_user: Profile | None = Depends(_optional_current_user),
    db: AsyncSession = Depends(get_db),
) -> HelpSearchOut:
    needle = q.strip().lower()
    art_rows = (
        await db.scalars(select(HelpArticleRecord).order_by(HelpArticleRecord.sort_order.asc()))
    ).all()
    if category and category != "all":
        art_rows = [a for a in art_rows if a.category_id == category]
    if needle:
        art_rows = [
            a
            for a in art_rows
            if needle in a.title.lower()
            or needle in a.summary.lower()
            or needle in a.body.lower()
        ]
    faqs = await list_faqs(category=category, q=q, current_user=current_user, db=db)
    return HelpSearchOut(
        query=q,
        articles=[_article_to_out(a) for a in art_rows],
        faqs=faqs,
    )


# ---------------- FAQ & Article Feedback ----------------


@router.get("/faqs/feedback/me", response_model=dict[str, bool])
async def get_my_faq_feedback_map(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, bool]:
    rows = (
        await db.scalars(
            select(HelpFaqFeedbackRecord).where(
                HelpFaqFeedbackRecord.user_id == current_user.id
            )
        )
    ).all()
    return {r.faq_id: r.helpful for r in rows}


@router.get("/faqs/{faq_id}/feedback", response_model=FaqFeedbackOut)
async def get_faq_feedback(
    faq_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FaqFeedbackOut:
    rec = await db.scalar(
        select(HelpFaqFeedbackRecord).where(
            HelpFaqFeedbackRecord.faq_id == faq_id,
            HelpFaqFeedbackRecord.user_id == current_user.id,
        )
    )
    return FaqFeedbackOut(
        faq_id=faq_id,
        helpful=rec.helpful if rec else None,
        updated_at=rec.updated_at if rec else None,
    )


@router.put("/faqs/{faq_id}/feedback", response_model=FaqFeedbackOut)
async def upsert_faq_feedback(
    faq_id: str,
    payload: FaqFeedbackRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FaqFeedbackOut:
    faq = await db.get(HelpFaqRecord, faq_id)
    if faq is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="FAQ not found.")
    rec = await db.scalar(
        select(HelpFaqFeedbackRecord).where(
            HelpFaqFeedbackRecord.faq_id == faq_id,
            HelpFaqFeedbackRecord.user_id == current_user.id,
        )
    )
    now = datetime.now(timezone.utc)
    if rec is None:
        rec = HelpFaqFeedbackRecord(
            id=f"faqfb-{uuid4().hex[:10]}",
            faq_id=faq_id,
            user_id=current_user.id,
            helpful=payload.helpful,
            updated_at=now,
        )
        db.add(rec)
    else:
        rec.helpful = payload.helpful
        rec.updated_at = now
    await db.commit()
    return FaqFeedbackOut(faq_id=faq_id, helpful=rec.helpful, updated_at=rec.updated_at)


@router.delete("/faqs/{faq_id}/feedback", status_code=status.HTTP_204_NO_CONTENT)
async def delete_faq_feedback(
    faq_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Response:
    rec = await db.scalar(
        select(HelpFaqFeedbackRecord).where(
            HelpFaqFeedbackRecord.faq_id == faq_id,
            HelpFaqFeedbackRecord.user_id == current_user.id,
        )
    )
    if rec is not None:
        await db.delete(rec)
        await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/articles/{article_id}/feedback", response_model=ArticleFeedbackOut)
async def get_article_feedback(
    article_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ArticleFeedbackOut:
    rec = await db.scalar(
        select(HelpArticleFeedbackRecord).where(
            HelpArticleFeedbackRecord.article_id == article_id,
            HelpArticleFeedbackRecord.user_id == current_user.id,
        )
    )
    if rec is None:
        return ArticleFeedbackOut(article_id=article_id)
    return ArticleFeedbackOut(
        article_id=article_id,
        helpful=rec.helpful,
        reasons=rec.reasons,
        comment=rec.comment,
        updated_at=rec.updated_at,
    )


@router.put("/articles/{article_id}/feedback", response_model=ArticleFeedbackOut)
async def upsert_article_feedback(
    article_id: str,
    payload: ArticleFeedbackRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ArticleFeedbackOut:
    rec = await db.scalar(
        select(HelpArticleFeedbackRecord).where(
            HelpArticleFeedbackRecord.article_id == article_id,
            HelpArticleFeedbackRecord.user_id == current_user.id,
        )
    )
    now = datetime.now(timezone.utc)
    if rec is None:
        rec = HelpArticleFeedbackRecord(
            id=f"artfb-{uuid4().hex[:10]}",
            article_id=article_id,
            user_id=current_user.id,
            helpful=payload.helpful,
            reasons=payload.reasons,
            comment=payload.comment.strip(),
            updated_at=now,
        )
        db.add(rec)
    else:
        rec.helpful = payload.helpful
        rec.reasons = payload.reasons
        rec.comment = payload.comment.strip()
        rec.updated_at = now
    await db.commit()
    return ArticleFeedbackOut(
        article_id=article_id,
        helpful=rec.helpful,
        reasons=rec.reasons,
        comment=rec.comment,
        updated_at=rec.updated_at,
    )


@router.delete("/articles/{article_id}/feedback", status_code=status.HTTP_204_NO_CONTENT)
async def delete_article_feedback(
    article_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Response:
    rec = await db.scalar(
        select(HelpArticleFeedbackRecord).where(
            HelpArticleFeedbackRecord.article_id == article_id,
            HelpArticleFeedbackRecord.user_id == current_user.id,
        )
    )
    if rec is not None:
        await db.delete(rec)
        await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---------------- Support Tickets & Threading ----------------


@router.get("/tickets/summary", response_model=SupportTicketsSummaryOut)
async def get_tickets_summary(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SupportTicketsSummaryOut:
    rows = (
        await db.scalars(
            select(SupportTicketRecord).where(SupportTicketRecord.user_id == current_user.id)
        )
    ).all()
    return SupportTicketsSummaryOut(
        total=len(rows),
        active=sum(1 for t in rows if t.status in ("Open", "In Progress", "Awaiting You")),
        awaiting_you=sum(1 for t in rows if t.status == "Awaiting You"),
        resolved=sum(1 for t in rows if t.status == "Resolved"),
        closed=sum(1 for t in rows if t.status == "Closed"),
    )


@router.get("/tickets", response_model=list[SupportTicketOut])
async def list_tickets(
    status_filter: str | None = Query(default=None, alias="status"),
    category: str | None = Query(default=None),
    q: str | None = Query(default=None),
    unread_only: bool = Query(default=False),
    with_attachments: bool = Query(default=False),
    days: int | None = Query(default=None, ge=1, le=365),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[SupportTicketOut]:
    stmt = (
        select(SupportTicketRecord)
        .where(SupportTicketRecord.user_id == current_user.id)
        .order_by(SupportTicketRecord.updated_at.desc(), SupportTicketRecord.created_at.desc())
    )
    if status_filter and status_filter != "All":
        stmt = stmt.where(SupportTicketRecord.status == status_filter)
    if category and category != "All":
        stmt = stmt.where(SupportTicketRecord.category == category)
    if unread_only:
        stmt = stmt.where(SupportTicketRecord.unread_replies > 0)
    if with_attachments:
        stmt = stmt.where(SupportTicketRecord.attachment_count > 0)
    if days is not None:
        cutoff = datetime.now(timezone.utc) - timedelta(days=days)
        stmt = stmt.where(SupportTicketRecord.updated_at >= cutoff)

    rows = (await db.scalars(stmt)).all()
    if q and q.strip():
        needle = q.strip().lower()
        rows = [
            t
            for t in rows
            if needle in t.subject.lower()
            or needle in t.id.lower()
            or needle in (t.ticket_ref or "").lower()
            or needle in t.category.lower()
            or needle in t.message.lower()
        ]
    return [_ticket_to_out(t) for t in rows]


@router.post(
    "/tickets",
    response_model=SupportTicketOut,
    status_code=status.HTTP_201_CREATED,
)
async def submit_ticket(
    payload: SupportTicketCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SupportTicketOut:
    if payload.idempotency_key:
        existing = await db.scalar(
            select(SupportTicketRecord).where(
                SupportTicketRecord.user_id == current_user.id,
                SupportTicketRecord.idempotency_key == payload.idempotency_key,
            )
        )
        if existing is not None:
            return _ticket_to_out(existing)

    now = datetime.now(timezone.utc)
    ticket_id = f"HLR-SUP-{now.year}-{uuid4().hex[:5].upper()}"
    rec = SupportTicketRecord(
        id=ticket_id,
        user_id=current_user.id,
        ticket_ref=ticket_id,
        subject=payload.subject.strip(),
        category=payload.category.strip(),
        issue_type=payload.issue_type.strip() or "General Inquiry",
        status="Open",
        message=payload.message.strip(),
        last_snippet=payload.message.strip()[:140],
        unread_replies=0,
        attachment_count=len(payload.attachments),
        device_info=payload.device_info,
        idempotency_key=payload.idempotency_key,
        created_at=now,
        updated_at=now,
    )
    db.add(rec)
    await db.flush()

    db.add(
        SupportTicketMessageRecord(
            id=f"msg-{uuid4().hex[:10]}",
            ticket_id=rec.id,
            user_id=current_user.id,
            sender="patient",
            body=rec.message,
            attachments=payload.attachments,
            is_new=False,
            created_at=now,
        )
    )
    db.add(
        SupportTicketActivityRecord(
            id=f"act-{uuid4().hex[:10]}",
            ticket_id=rec.id,
            title="Support request created.",
            subtitle=f"Submitted under {rec.category}.",
            created_at=now,
        )
    )
    await record_audit(
        db,
        user_id=current_user.id,
        action="support.ticket.create",
        resource_type="support_ticket",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _ticket_to_out(rec)


async def _load_owned_ticket(
    db: AsyncSession,
    ticket_id: str,
    user_id: str,
) -> SupportTicketRecord:
    rec = await db.get(SupportTicketRecord, ticket_id)
    if rec is None or rec.user_id != user_id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Support ticket not found.")
    return rec


async def _build_ticket_detail(
    db: AsyncSession,
    rec: SupportTicketRecord,
) -> SupportTicketDetailOut:
    msgs = (
        await db.scalars(
            select(SupportTicketMessageRecord)
            .where(SupportTicketMessageRecord.ticket_id == rec.id)
            .order_by(SupportTicketMessageRecord.created_at.asc())
        )
    ).all()
    if not msgs:
        msgs = [
            SupportTicketMessageRecord(
                id=f"msg-init-{rec.id}",
                ticket_id=rec.id,
                user_id=rec.user_id,
                sender="patient",
                body=rec.message,
                attachments=[],
                is_new=False,
                created_at=rec.created_at,
            )
        ]

    acts = (
        await db.scalars(
            select(SupportTicketActivityRecord)
            .where(SupportTicketActivityRecord.ticket_id == rec.id)
            .order_by(SupportTicketActivityRecord.created_at.desc())
        )
    ).all()
    if not acts:
        acts = [
            SupportTicketActivityRecord(
                id=f"act-init-{rec.id}",
                ticket_id=rec.id,
                title="Support request created.",
                subtitle=f"Submitted under {rec.category}.",
                created_at=rec.created_at,
            )
        ]

    return SupportTicketDetailOut(
        **_ticket_to_out(rec).model_dump(),
        rating=rec.rating,
        rating_comment=rec.rating_comment,
        messages=[
            SupportTicketMessageOut(
                id=m.id,
                ticket_id=m.ticket_id,
                sender=m.sender,
                body=m.body,
                attachments=m.attachments or [],
                is_new=m.is_new,
                created_at=m.created_at,
            )
            for m in msgs
        ],
        activities=[
            SupportTicketActivityOut(
                id=a.id,
                title=a.title,
                subtitle=a.subtitle,
                created_at=a.created_at,
            )
            for a in acts
        ],
    )


@router.get("/tickets/{ticket_id}", response_model=SupportTicketDetailOut)
async def get_ticket_detail(
    ticket_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SupportTicketDetailOut:
    rec = await _load_owned_ticket(db, ticket_id, current_user.id)
    return await _build_ticket_detail(db, rec)


@router.post(
    "/tickets/{ticket_id}/messages",
    response_model=SupportTicketDetailOut,
    status_code=status.HTTP_201_CREATED,
)
async def post_ticket_reply(
    ticket_id: str,
    payload: SupportTicketMessageCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SupportTicketDetailOut:
    rec = await _load_owned_ticket(db, ticket_id, current_user.id)
    if rec.status == "Closed":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Closed tickets must be reopened before adding a reply.",
        )

    now = datetime.now(timezone.utc)
    body = payload.body.strip()
    db.add(
        SupportTicketMessageRecord(
            id=f"msg-{uuid4().hex[:10]}",
            ticket_id=rec.id,
            user_id=current_user.id,
            sender="patient",
            body=body,
            attachments=payload.attachments,
            is_new=False,
            created_at=now,
        )
    )
    db.add(
        SupportTicketActivityRecord(
            id=f"act-{uuid4().hex[:10]}",
            ticket_id=rec.id,
            title="You replied to support.",
            subtitle=body[:120],
            created_at=now,
        )
    )
    if rec.status == "Awaiting You":
        rec.status = "In Progress"
    rec.unread_replies = 0
    rec.attachment_count += len(payload.attachments)
    rec.last_snippet = f"You replied: {body[:120]}"
    rec.updated_at = now
    await db.commit()
    await db.refresh(rec)
    return await _build_ticket_detail(db, rec)


@router.patch("/tickets/{ticket_id}", response_model=SupportTicketDetailOut)
async def patch_ticket(
    ticket_id: str,
    payload: SupportTicketPatchRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SupportTicketDetailOut:
    rec = await _load_owned_ticket(db, ticket_id, current_user.id)
    now = datetime.now(timezone.utc)

    if payload.mark_read:
        rec.unread_replies = 0
        msgs = (
            await db.scalars(
                select(SupportTicketMessageRecord).where(
                    SupportTicketMessageRecord.ticket_id == rec.id,
                    SupportTicketMessageRecord.is_new.is_(True),
                )
            )
        ).all()
        for m in msgs:
            m.is_new = False

    if payload.status is not None and payload.status != rec.status:
        rec.status = payload.status
        rec.unread_replies = 0
        rec.updated_at = now
        if payload.status == "Resolved":
            db.add(
                SupportTicketActivityRecord(
                    id=f"act-{uuid4().hex[:10]}",
                    ticket_id=rec.id,
                    title="Marked as Resolved.",
                    subtitle="You marked this support request as resolved.",
                    created_at=now,
                )
            )
        elif payload.status == "Closed":
            db.add(
                SupportTicketActivityRecord(
                    id=f"act-{uuid4().hex[:10]}",
                    ticket_id=rec.id,
                    title="Ticket closed.",
                    subtitle="This support request has been closed.",
                    created_at=now,
                )
            )
        elif payload.status == "Open":
            reason_text = (payload.reason or "Ticket reopened by patient.").strip()
            rec.last_snippet = reason_text[:140]
            db.add(
                SupportTicketMessageRecord(
                    id=f"msg-{uuid4().hex[:10]}",
                    ticket_id=rec.id,
                    user_id=current_user.id,
                    sender="system",
                    body="Ticket reopened",
                    created_at=now,
                )
            )
            db.add(
                SupportTicketMessageRecord(
                    id=f"msg-{uuid4().hex[:10]}",
                    ticket_id=rec.id,
                    user_id=current_user.id,
                    sender="patient",
                    body=reason_text,
                    created_at=now,
                )
            )
            db.add(
                SupportTicketActivityRecord(
                    id=f"act-{uuid4().hex[:10]}",
                    ticket_id=rec.id,
                    title="Ticket reopened.",
                    subtitle=reason_text[:120],
                    created_at=now,
                )
            )

    if payload.rating is not None:
        rec.rating = payload.rating
        rec.rating_comment = (payload.rating_comment or "").strip()
        rec.updated_at = now

    await db.commit()
    await db.refresh(rec)
    return await _build_ticket_detail(db, rec)


# ---------------- App Product Feedback ----------------


@router.post(
    "/feedback",
    response_model=AppFeedbackOut,
    status_code=status.HTTP_201_CREATED,
)
async def submit_app_feedback(
    payload: AppFeedbackCreateRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AppFeedbackOut:
    now = datetime.now(timezone.utc)
    fb_ref = f"HLR-FB-{now.year}-{uuid4().hex[:6].upper()}"
    rec = AppFeedbackRecord(
        id=f"fb-{uuid4().hex[:10]}",
        feedback_ref=fb_ref,
        user_id=current_user.id,
        experience_rating=payload.experience_rating,
        feedback_type=payload.feedback_type.strip(),
        module_name=payload.module_name.strip(),
        subject=payload.subject.strip(),
        details=payload.details.strip(),
        allow_follow_up=payload.allow_follow_up,
        include_technical_info=payload.include_technical_info,
        device_info=payload.device_info,
        screenshots=payload.screenshots,
        created_at=now,
    )
    db.add(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="support.feedback.create",
        resource_type="app_feedback",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return AppFeedbackOut(
        id=rec.id,
        feedback_ref=rec.feedback_ref,
        experience_rating=rec.experience_rating,
        feedback_type=rec.feedback_type,
        module_name=rec.module_name,
        subject=rec.subject,
        details=rec.details,
        allow_follow_up=rec.allow_follow_up,
        include_technical_info=rec.include_technical_info,
        created_at=rec.created_at,
    )


@router.get("/feedback", response_model=list[AppFeedbackOut])
async def list_my_app_feedback(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[AppFeedbackOut]:
    rows = (
        await db.scalars(
            select(AppFeedbackRecord)
            .where(AppFeedbackRecord.user_id == current_user.id)
            .order_by(AppFeedbackRecord.created_at.desc())
        )
    ).all()
    return [
        AppFeedbackOut(
            id=r.id,
            feedback_ref=r.feedback_ref,
            experience_rating=r.experience_rating,
            feedback_type=r.feedback_type,
            module_name=r.module_name,
            subject=r.subject,
            details=r.details,
            allow_follow_up=r.allow_follow_up,
            include_technical_info=r.include_technical_info,
            created_at=r.created_at,
        )
        for r in rows
    ]
