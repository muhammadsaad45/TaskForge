from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class ProjectCreate(BaseModel):
    """Payload for creating a new project."""

    name: str = Field(min_length=1, max_length=150)
    description: str | None = Field(default=None, max_length=2000)


class ProjectUpdate(BaseModel):
    """Payload for updating an existing project."""

    name: str | None = Field(default=None, min_length=1, max_length=150)
    description: str | None = Field(default=None, max_length=2000)


class ProjectProgressSummary(BaseModel):
    """Progress breakdown for a project's tasks."""

    project_id: int
    project_name: str
    total_tasks: int
    todo_tasks: int
    in_progress_tasks: int
    completed_tasks: int
    completion_percentage: float


class ProjectResponse(BaseModel):
    """Project resource representation."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    description: str | None
    owner_id: int
    created_at: datetime
    updated_at: datetime


class ProjectDetailResponse(ProjectResponse):
    """Project resource with embedded task progress summary."""

    progress: ProjectProgressSummary
