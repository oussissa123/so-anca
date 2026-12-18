import os
import tempfile
import uuid

_tmp = tempfile.mkdtemp(prefix="gsf-test-")
os.environ.setdefault("GSF_DATABASE_URL", f"sqlite:///{_tmp}/test.db")
os.environ["GSF_LOCAL_STORAGE_DIR"] = f"{_tmp}/storage"
os.environ["GSF_CELERY_EAGER"] = "1"
os.environ["GSF_OTP_MAX_PER_IP"] = "1000"

import pyotp  # noqa: E402
import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app.db import Base, SessionLocal, engine  # noqa: E402
from app.ids import uuid7  # noqa: E402
from app.main import app  # noqa: E402
from app.models import ControlItem, LegalDocument, SourceSentence, User  # noqa: E402
from app.security import hash_password  # noqa: E402
from app.services import dashboard  # noqa: E402


@pytest.fixture(autouse=True)
def fresh_db():
    Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    dashboard.clear_cache()
    db = SessionLocal()
    for t in ("terms", "license", "privacy"):
        db.add(LegalDocument(doc_type=t, version="1.0", lang="fr", title=t, body="texte"))
    db.commit()
    db.close()
    yield


@pytest.fixture
def db():
    s = SessionLocal()
    yield s
    s.close()


@pytest.fixture
def client():
    return TestClient(app)


class Api:
    def __init__(self, client: TestClient, token: str, user_id: str):
        self.c = client
        self.h = {"Authorization": f"Bearer {token}"}
        self.user_id = user_id

    def get(self, url, **kw):
        return self.c.get("/api/v1" + url, headers=self.h, **kw)

    def post(self, url, json=None, **kw):
        return self.c.post("/api/v1" + url, json=json, headers=self.h, **kw)

    def patch(self, url, json=None):
        return self.c.patch("/api/v1" + url, json=json, headers=self.h)

    def put(self, url, json=None):
        return self.c.put("/api/v1" + url, json=json, headers=self.h)

    def delete(self, url):
        return self.c.delete("/api/v1" + url, headers=self.h)


_counter = {"n": 0}


def login(client, email=None, profile=True, validator=False, device_id=None):
    _counter["n"] += 1
    email = email or f"user{_counter['n']}@exemple.org"
    r = client.post("/api/v1/auth/otp/request", json={"email": email})
    assert r.status_code == 200, r.text
    body = r.json()
    r = client.post(
        "/api/v1/auth/otp/verify",
        json={"challenge_id": body["challenge_id"], "code": body["dev_code"], "device_id": device_id},
    )
    assert r.status_code == 200, r.text
    tok = r.json()
    api = Api(client, tok["access_token"], tok["user_id"])
    api.refresh_token = tok["refresh_token"]
    if profile:
        r = api.patch(
            "/me",
            {
                "pseudonym": f"user{_counter['n']}",
                "variety": "gao",
                "region": "Gao",
                "country": "ML",
                "phone_country": "ML",
                "phone": f"7{_counter['n']:07d}",
                "native_lang": "ses",
                "level_fra": 4,
                "level_ses": 5,
            },
        )
        assert r.status_code == 200, r.text
    if validator:
        s = SessionLocal()
        u = s.get(User, uuid.UUID(api.user_id))
        u.roles = ["contributor", "validator"]
        u.reliability = 0.9
        s.commit()
        s.close()
    return api


@pytest.fixture
def make_user(client):
    def _make(**kw):
        return login(client, **kw)

    return _make


def staff_login(client, roles=("admin",), pseudonym=None):
    s = SessionLocal()
    secret = pyotp.random_base32()
    name = pseudonym or f"staff{uuid7().hex[-6:]}"
    u = User(
        pseudonym=name,
        roles=[*roles, "contributor"],
        password_hash=hash_password("motdepasse-solide"),
        totp_secret=secret,
        profile_done=True,
    )
    s.add(u)
    s.commit()
    uid = str(u.id)
    s.close()
    r = client.post(
        "/api/v1/admin/auth/login",
        json={"login": name, "password": "motdepasse-solide", "totp": pyotp.TOTP(secret).now()},
    )
    assert r.status_code == 200, r.text
    return Api(client, r.json()["access_token"], uid)


@pytest.fixture
def make_staff(client):
    def _make(*roles):
        return staff_login(client, roles or ("admin",))

    return _make


def add_sources(n=5, lang="fra", domain="vie_quotidienne", target_count=1, mt_output=None):
    s = SessionLocal()
    ids = []
    for _ in range(n):
        text = f"Phrase française numéro {uuid7().hex[-8:]} pour le test."
        src = SourceSentence(
            lang=lang, text=text, text_normalized=text, domain=domain, target_count=target_count, mt_output=mt_output
        )
        s.add(src)
        s.flush()
        ids.append(src.id)
    s.commit()
    s.close()
    return ids


def add_control(kind="translate", expected=("ay ga koy habu",), entry=False, decision=None, shown=None):
    s = SessionLocal()
    src = SourceSentence(
        lang="fra",
        text="Je vais au marché.",
        text_normalized="Je vais au marché.",
        is_control=True,
        active=False,
        domain="vie_quotidienne",
    )
    s.add(src)
    s.flush()
    c = ControlItem(
        kind=kind,
        source_sentence_id=src.id,
        expected_answers=list(expected),
        tolerance=0.2,
        entry_test=entry,
        expected_decision=decision,
        shown_translation=shown,
    )
    s.add(c)
    s.commit()
    cid = c.id
    s.close()
    return cid


SES_WORDS = [
    "ay",
    "ga",
    "koy",
    "habu",
    "ni",
    "boro",
    "kaa",
    "hari",
    "ize",
    "fu",
    "dumi",
    "tondi",
    "wayna",
    "kuuru",
    "goy",
    "bon",
    "yer",
    "nda",
    "haw",
    "ber",
]


def ses_text(seed=None):
    import random

    rng = random.Random(seed)
    return " ".join(rng.choice(SES_WORDS) for _ in range(rng.randint(3, 6))).capitalize() + "."
