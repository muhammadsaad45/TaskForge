from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.project import Project
from app.models.task import Task, TaskStatus
from app.models.user import User
from app.schemas.project import (
    ProjectCreate,
    ProjectDetailResponse,
    ProjectProgressSummary,
    ProjectUpdate,
)


def list_projects(db: Session, current_user: User) -> list[Project]:
    """List all projects owned by the authenticated user."""
    stmt = (
        select(Project)
        .where(Project.owner_id == current_user.id)
        .order_by(Project.created_at.desc(), Project.id.desc())
    )
    return list(db.scalars(stmt).all())


def create_project(db: Session, current_user: User, payload: ProjectCreate) -> Project:
    """Create a new project owned by the authenticated user."""
    project = Project(
        name=payload.name.strip(),
        description=payload.description,
        owner_id=current_user.id,
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    return project


def get_user_project_or_404(db: Session, current_user: User, project_id: int) -> Project:
    """Fetch a project owned by current_user or raise 404."""
    project = db.scalar(
        select(Project).where(
            Project.id == project_id,
            Project.owner_id == current_user.id,
        )
    )
    if project is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Project not found",
        )
    return project


def get_project_progress_summary(
    db: Session,
    current_user: User,
    project_id: int,
) -> ProjectProgressSummary:
    """Compute task counts and completion percentage for a user's project."""
    project = get_user_project_or_404(db, current_user, project_id)
    tasks = list(
        db.scalars(
            select(Task).where(
                Task.project_id == project.id,
                Task.owner_id == current_user.id,
            )
        ).all()
    )

    total_tasks = len(tasks)
    todo_tasks = sum(1 for task in tasks if task.status == TaskStatus.TODO)
    in_progress_tasks = sum(1 for task in tasks if task.status == TaskStatus.IN_PROGRESS)
    completed_tasks = sum(1 for task in tasks if task.status == TaskStatus.COMPLETED)
    completion_percentage = (
        round((completed_tasks / total_tasks) * 100.0, 2) if total_tasks > 0 else 0.0
    )

    return ProjectProgressSummary(
        project_id=project.id,
        project_name=project.name,
        total_tasks=total_tasks,
        todo_tasks=todo_tasks,
        in_progress_tasks=in_progress_tasks,
        completed_tasks=completed_tasks,
        completion_percentage=completion_percentage,
    )


def get_project_detail(
    db: Session,
    current_user: User,
    project_id: int,
) -> ProjectDetailResponse:
    """Return a project along with its computed progress summary."""
    project = get_user_project_or_404(db, current_user, project_id)
    progress = get_project_progress_summary(db, current_user, project.id)
    return ProjectDetailResponse(
        id=project.id,
        name=project.name,
        description=project.description,
        owner_id=project.owner_id,
        created_at=project.created_at,
        updated_at=project.updated_at,
        progress=progress,
    )


def update_project(
    db: Session,
    current_user: User,
    project_id: int,
    payload: ProjectUpdate,
) -> Project:
    """Update fields on an owned project."""
    project = get_user_project_or_404(db, current_user, project_id)
    fields_set = payload.model_fields_set

    if "name" in fields_set and payload.name is not None:
        project.name = payload.name.strip()
    if "description" in fields_set:
        project.description = payload.description

    db.commit()
    db.refresh(project)
    return project


def delete_project(db: Session, current_user: User, project_id: int) -> None:
    """Delete an owned project and cascade-delete its tasks."""
    project = get_user_project_or_404(db, current_user, project_id)
    db.delete(project)
    db.commit()
