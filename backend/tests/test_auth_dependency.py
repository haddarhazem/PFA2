import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials

from app.dependencies.auth import get_current_user
import app.dependencies.auth as auth_dep


class _FakeResult:
    def __init__(self, user):
        self._user = user

    def scalar_one_or_none(self):
        return self._user


class _FakeDB:
    def __init__(self, user):
        self._user = user

    async def execute(self, _query):
        return _FakeResult(self._user)


class _DummyUser:
    def __init__(
        self,
        user_id="f7bdba5a-e28d-42b6-ada7-7c1a0fa73722",
        email="ahmed@example.com",
        role="user",
        is_active=True,
    ):
        self.id = user_id
        self.email = email
        self.role = role
        self.is_active = is_active


@pytest.mark.asyncio
async def test_get_current_user_success(monkeypatch):
    def fake_verify_access_token(_token: str):
        return {"sub": "f7bdba5a-e28d-42b6-ada7-7c1a0fa73722", "type": "access"}

    monkeypatch.setattr(auth_dep, "verify_access_token", fake_verify_access_token)

    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="valid.token",
    )
    db = _FakeDB(_DummyUser())

    user = await get_current_user(credentials=credentials, db=db)

    assert user.email == "ahmed@example.com"
    assert user.is_active is True


@pytest.mark.asyncio
async def test_get_current_user_missing_credentials():
    db = _FakeDB(_DummyUser())

    with pytest.raises(HTTPException) as exc:
        await get_current_user(credentials=None, db=db)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"


@pytest.mark.asyncio
async def test_get_current_user_wrong_scheme():
    db = _FakeDB(_DummyUser())
    credentials = HTTPAuthorizationCredentials(scheme="Basic", credentials="abc")

    with pytest.raises(HTTPException) as exc:
        await get_current_user(credentials=credentials, db=db)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"


@pytest.mark.asyncio
async def test_get_current_user_invalid_token(monkeypatch):
    def fake_verify_access_token(_token: str):
        raise ValueError("invalid")

    monkeypatch.setattr(auth_dep, "verify_access_token", fake_verify_access_token)

    credentials = HTTPAuthorizationCredentials(scheme="Bearer", credentials="bad.token")
    db = _FakeDB(_DummyUser())

    with pytest.raises(HTTPException) as exc:
        await get_current_user(credentials=credentials, db=db)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"


@pytest.mark.asyncio
async def test_get_current_user_user_not_found(monkeypatch):
    def fake_verify_access_token(_token: str):
        return {"sub": "f7bdba5a-e28d-42b6-ada7-7c1a0fa73722", "type": "access"}

    monkeypatch.setattr(auth_dep, "verify_access_token", fake_verify_access_token)

    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer", credentials="valid.token"
    )
    db = _FakeDB(None)

    with pytest.raises(HTTPException) as exc:
        await get_current_user(credentials=credentials, db=db)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"


@pytest.mark.asyncio
async def test_get_current_user_inactive_user(monkeypatch):
    def fake_verify_access_token(_token: str):
        return {"sub": "f7bdba5a-e28d-42b6-ada7-7c1a0fa73722", "type": "access"}

    monkeypatch.setattr(auth_dep, "verify_access_token", fake_verify_access_token)

    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer", credentials="valid.token"
    )
    db = _FakeDB(_DummyUser(is_active=False))

    with pytest.raises(HTTPException) as exc:
        await get_current_user(credentials=credentials, db=db)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"
