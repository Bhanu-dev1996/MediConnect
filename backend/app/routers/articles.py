from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import (
    ArticleBookmarkRecord,
    ArticleCategoryRecord,
    ArticleRecord,
    Profile,
)
from app.schemas.models import ArticleCategoryOut, ArticleOut

router = APIRouter(prefix="/articles", tags=["Phase 2: Articles"])


async def _load_categories_map(db: AsyncSession) -> dict[str, str]:
    cats = (await db.scalars(select(ArticleCategoryRecord))).all()
    return {c.id: c.name for c in cats}


async def _load_bookmarked_ids(db: AsyncSession, user_id: str) -> set[str]:
    bms = (
        await db.scalars(
            select(ArticleBookmarkRecord).where(
                ArticleBookmarkRecord.user_id == user_id
            )
        )
    ).all()
    return {b.article_id for b in bms}


def _to_out(
    article: ArticleRecord,
    cat_map: dict[str, str],
    bookmarked_ids: set[str],
) -> ArticleOut:
    return ArticleOut(
        id=article.id,
        category_id=article.category_id,
        category_name=cat_map.get(article.category_id, "Wellness"),
        title=article.title,
        slug=article.slug,
        summary=article.summary,
        content=article.content,
        cover_image_url=article.cover_image_url,
        author_name=article.author_name,
        status=article.status,
        reading_time_minutes=article.reading_time_minutes,
        is_featured=article.is_featured,
        is_bookmarked=article.id in bookmarked_ids,
        published_at=article.published_at,
    )


@router.get("/categories", response_model=list[ArticleCategoryOut])
async def list_article_categories(
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ArticleCategoryOut]:
    cats = (
        await db.scalars(
            select(ArticleCategoryRecord).order_by(ArticleCategoryRecord.name.asc())
        )
    ).all()
    return [ArticleCategoryOut.model_validate(c) for c in cats]


@router.get("/bookmarks", response_model=list[ArticleOut])
async def list_bookmarked_articles(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ArticleOut]:
    bookmarked_ids = await _load_bookmarked_ids(db, current_user.id)
    if not bookmarked_ids:
        return []
    cat_map = await _load_categories_map(db)
    articles = (
        await db.scalars(
            select(ArticleRecord)
            .where(
                ArticleRecord.status == "published",
                ArticleRecord.id.in_(bookmarked_ids),
            )
            .order_by(ArticleRecord.published_at.desc())
        )
    ).all()
    return [_to_out(a, cat_map, bookmarked_ids) for a in articles]


@router.get("", response_model=list[ArticleOut])
async def list_articles(
    q: str = Query(default="", max_length=100),
    category: str | None = Query(default=None),
    max_read_minutes: int | None = Query(default=None, ge=1),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ArticleOut]:
    cat_map = await _load_categories_map(db)
    bookmarked_ids = await _load_bookmarked_ids(db, current_user.id)
    articles = (
        await db.scalars(
            select(ArticleRecord)
            .where(ArticleRecord.status == "published")
            .order_by(ArticleRecord.published_at.desc())
        )
    ).all()

    needle = q.strip().lower()
    cat_filter = category.strip().lower() if category else None
    filtered: list[ArticleOut] = []
    for a in articles:
        cat_name = cat_map.get(a.category_id, "Wellness")
        if cat_filter and cat_filter != cat_name.lower():
            continue
        if max_read_minutes is not None and a.reading_time_minutes > max_read_minutes:
            continue
        if needle and not (
            needle in a.title.lower()
            or needle in a.summary.lower()
            or needle in cat_name.lower()
        ):
            continue
        filtered.append(_to_out(a, cat_map, bookmarked_ids))

    return filtered[offset : offset + limit]


@router.get("/{article_id}", response_model=ArticleOut)
async def get_article_detail(
    article_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ArticleOut:
    article = await db.get(ArticleRecord, article_id)
    if article is None or article.status != "published":
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Article not found"
        )
    cat_map = await _load_categories_map(db)
    bookmarked_ids = await _load_bookmarked_ids(db, current_user.id)
    return _to_out(article, cat_map, bookmarked_ids)


@router.post(
    "/{article_id}/bookmark",
    response_model=dict[str, bool],
    status_code=status.HTTP_201_CREATED,
)
async def bookmark_article(
    article_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, bool]:
    article = await db.get(ArticleRecord, article_id)
    if article is None or article.status != "published":
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Article not found"
        )
    existing = await db.scalar(
        select(ArticleBookmarkRecord).where(
            ArticleBookmarkRecord.user_id == current_user.id,
            ArticleBookmarkRecord.article_id == article_id,
        )
    )
    if existing is None:
        db.add(ArticleBookmarkRecord(user_id=current_user.id, article_id=article_id))
        await db.commit()
    return {"is_bookmarked": True}


@router.delete("/{article_id}/bookmark", response_model=dict[str, bool])
async def remove_bookmark(
    article_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, bool]:
    existing = await db.scalar(
        select(ArticleBookmarkRecord).where(
            ArticleBookmarkRecord.user_id == current_user.id,
            ArticleBookmarkRecord.article_id == article_id,
        )
    )
    if existing is not None:
        await db.delete(existing)
        await db.commit()
    return {"is_bookmarked": False}
