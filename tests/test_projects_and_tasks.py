from fastapi.testclient import TestClient


def test_project_crud_and_progress_summary(
    client: TestClient,
    user_a_headers: dict[str, str],
) -> None:
    # Create project
    create_res = client.post(
        "/projects",
        json={"name": "AWS Migration", "description": "Deploy TaskForge to EC2"},
        headers=user_a_headers,
    )
    assert create_res.status_code == 201
    project = create_res.json()
    project_id = project["id"]
    assert project["name"] == "AWS Migration"

    # Empty project progress = 0%
    summary_empty = client.get(f"/projects/{project_id}/summary", headers=user_a_headers)
    assert summary_empty.status_code == 200
    assert summary_empty.json()["total_tasks"] == 0
    assert summary_empty.json()["completion_percentage"] == 0.0

    # List projects
    list_res = client.get("/projects", headers=user_a_headers)
    assert list_res.status_code == 200
    assert len(list_res.json()) == 1

    # Update project
    upd_res = client.put(
        f"/projects/{project_id}",
        json={"name": "AWS Migration v2"},
        headers=user_a_headers,
    )
    assert upd_res.status_code == 200
    assert upd_res.json()["name"] == "AWS Migration v2"

    # Delete project
    del_res = client.delete(f"/projects/{project_id}", headers=user_a_headers)
    assert del_res.status_code == 204
    assert client.get(f"/projects/{project_id}", headers=user_a_headers).status_code == 404


def test_task_crud_filters_and_progress_calculation(
    client: TestClient,
    user_a_headers: dict[str, str],
) -> None:
    proj_res = client.post(
        "/projects",
        json={"name": "Observability"},
        headers=user_a_headers,
    )
    project_id = proj_res.json()["id"]

    # Create 3 tasks across statuses and priorities
    t1 = client.post(
        "/tasks",
        json={
            "title": "Configure Prometheus",
            "priority": "High",
            "status": "Completed",
            "due_date": "2026-12-31",
            "project_id": project_id,
        },
        headers=user_a_headers,
    )
    assert t1.status_code == 201
    t1_id = t1.json()["id"]

    t2 = client.post(
        "/tasks",
        json={
            "title": "Configure Loki",
            "priority": "Medium",
            "status": "In Progress",
            "project_id": project_id,
        },
        headers=user_a_headers,
    )
    assert t2.status_code == 201

    t3 = client.post(
        "/tasks",
        json={
            "title": "Create Grafana dashboard",
            "priority": "Low",
            "status": "To Do",
            "project_id": project_id,
        },
        headers=user_a_headers,
    )
    assert t3.status_code == 201

    # Filter tasks by status & priority
    filtered = client.get(
        f"/tasks?project_id={project_id}&status=Completed&priority=High",
        headers=user_a_headers,
    )
    assert filtered.status_code == 200
    assert len(filtered.json()) == 1
    assert filtered.json()[0]["id"] == t1_id

    # Project detail includes accurate progress summary (1/3 = 33.33%)
    detail = client.get(f"/projects/{project_id}", headers=user_a_headers)
    assert detail.status_code == 200
    progress = detail.json()["progress"]
    assert progress["total_tasks"] == 3
    assert progress["todo_tasks"] == 1
    assert progress["in_progress_tasks"] == 1
    assert progress["completed_tasks"] == 1
    assert progress["completion_percentage"] == 33.33

    # Update task to Completed -> 66.67%
    t2_id = t2.json()["id"]
    upd_task = client.put(
        f"/tasks/{t2_id}",
        json={"status": "Completed"},
        headers=user_a_headers,
    )
    assert upd_task.status_code == 200
    assert upd_task.json()["status"] == "Completed"

    summary_after = client.get(f"/projects/{project_id}/summary", headers=user_a_headers)
    assert summary_after.json()["completion_percentage"] == 66.67

    # Delete a task
    assert client.delete(f"/tasks/{t1_id}", headers=user_a_headers).status_code == 204
    assert client.get(f"/tasks/{t1_id}", headers=user_a_headers).status_code == 404


def test_user_data_isolation(
    client: TestClient,
    user_a_headers: dict[str, str],
    user_b_headers: dict[str, str],
) -> None:
    # User A creates a project and a task
    proj_a = client.post(
        "/projects",
        json={"name": "Alice Private Project"},
        headers=user_a_headers,
    ).json()
    task_a = client.post(
        "/tasks",
        json={"title": "Alice Secret Task", "project_id": proj_a["id"]},
        headers=user_a_headers,
    ).json()

    # User B cannot see Alice's project or task in lists
    assert client.get("/projects", headers=user_b_headers).json() == []
    assert client.get("/tasks", headers=user_b_headers).json() == []

    # User B gets 404 on direct project/task access, update, delete, and summary
    assert client.get(f"/projects/{proj_a['id']}", headers=user_b_headers).status_code == 404
    assert (
        client.get(f"/projects/{proj_a['id']}/summary", headers=user_b_headers).status_code == 404
    )
    assert (
        client.put(
            f"/projects/{proj_a['id']}",
            json={"name": "Hijacked"},
            headers=user_b_headers,
        ).status_code
        == 404
    )
    assert client.delete(f"/projects/{proj_a['id']}", headers=user_b_headers).status_code == 404

    assert client.get(f"/tasks/{task_a['id']}", headers=user_b_headers).status_code == 404
    assert (
        client.put(
            f"/tasks/{task_a['id']}",
            json={"status": "Completed"},
            headers=user_b_headers,
        ).status_code
        == 404
    )
    assert client.delete(f"/tasks/{task_a['id']}", headers=user_b_headers).status_code == 404

    # User B cannot create a task inside User A's project
    cross_create = client.post(
        "/tasks",
        json={"title": "Injected Task", "project_id": proj_a["id"]},
        headers=user_b_headers,
    )
    assert cross_create.status_code == 404
