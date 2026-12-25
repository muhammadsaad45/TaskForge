from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.task import Task, TaskPriority, TaskStatus
from app.models.user import User
from app.schemas.task import TaskCreate, TaskUpdate
from app.services.project_service import get_user_project_or_404


def list_tasks(
    db: Session,
    current_user: User,
    project_id: int | None = None,
    task_status: TaskStatus | None = None,
    priority: TaskPriority | None = None,
) -> list[Task]:
    """List tasks owned by current_user with optional filters."""
    stmt = select(Task).where(Task.owner_id == current_user.id)

    if project_id is not None:
        stmt = stmt.where(Task.project_id == project_id)
    if task_status is not None:
        stmt = stmt.where(Task.status == task_status)
    if priority is not None:
        stmt = stmt.where(Task.priority == priority)

    stmt = stmt.order_by(Task.created_at.desc(), Task.id.desc())
    return list(db.scalars(stmt).all())


def create_task(db: Session, current_user: User, payload: TaskCreate) -> Task:
    """Create a task inside a project owned by current_user."""
    get_user_project_or_404(db, current_user, payload.project_id)

    task = Task(
        title=payload.title.strip(),
        description=payload.description,
        priority=payload.priority,
        status=payload.status,
        due_date=payload.due_date,
        project_id=payload.project_id,
        owner_id=current_user.id,
    )
    db.add(task)
    db.commit()
    db.refresh(task)
    return task


def get_user_task_or_404(db: Session, current_user: User, task_id: int) -> Task:
    """Fetch a task owned by current_user or raise 404."""
    task = db.scalar(
        select(Task).where(
            Task.id == task_id,
            Task.owner_id == current_user.id,
        )
    )
    if task is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Task not found",
        )
    return task


def update_task(
    db: Session,
    current_user: User,
    task_id: int,
    payload: TaskUpdate,
) -> Task:
    """Update fields on an owned task."""
    task = get_user_task_or_404(db, current_user, task_id)
    fields_set = payload.model_fields_set

    if "project_id" in fields_set and payload.project_id is not None:
        get_user_project_or_404(db, current_user, payload.project_id)
        task.project_id = payload.project_id
    if "title" in fields_set and payload.title is not None:
        task.title = payload.title.strip()
    if "description" in fields_set:
        task.description = payload.description
    if "priority" in fields_set and payload.priority is not None:
        task.priority = payload.priority
    if "status" in fields_set and payload.status is not None:
        task.status = payload.status
    if "due_date" in fields_set:
        task.due_date = payload.due_date

    db.commit()
    db.refresh(task)
    return task


def delete_task(db: Session, current_user: User, task_id: int) -> None:
    """Delete an owned task."""
    task = get_user_task_or_404(db, current_user, task_id)
    db.delete(task)
    db.commit()
