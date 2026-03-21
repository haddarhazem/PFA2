import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials

from app.routers import auth


@pytest.mark.asyncio
async def test_logout_success(monkeypatch):
    def fake_verify_access_token(token: str):
        return {"sub": "user-id", "type": "access"}

    monkeypatch.setattr(auth, "verify_access_token", fake_verify_access_token)

    creds = HTTPAuthorizationCredentials(scheme="Bearer", credentials="valid.token")
    response = await auth.logout(credentials=creds)

    assert response.message == "Logged out successfully"


@pytest.mark.asyncio
async def test_logout_missing_token():
    with pytest.raises(HTTPException) as exc:
        await auth.logout(credentials=None)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"


@pytest.mark.asyncio
async def test_logout_wrong_scheme():
    creds = HTTPAuthorizationCredentials(scheme="Basic", credentials="abc")

    with pytest.raises(HTTPException) as exc:
        await auth.logout(credentials=creds)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"


@pytest.mark.asyncio
async def test_logout_invalid_token(monkeypatch):
    def fake_verify_access_token(token: str):
        raise ValueError("Invalid token")

    monkeypatch.setattr(auth, "verify_access_token", fake_verify_access_token)

    creds = HTTPAuthorizationCredentials(scheme="Bearer", credentials="bad.token")

    with pytest.raises(HTTPException) as exc:
        await auth.logout(credentials=creds)

    assert exc.value.status_code == 401
    assert exc.value.detail == "Invalid or expired token"
