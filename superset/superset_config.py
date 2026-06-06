import json
import os

# ==============================================================================
# Database
# ==============================================================================

_db_url = os.environ.get('DATABASE_URL', '')
if not _db_url:
    raise RuntimeError(
        "DATABASE_URL is not set. "
        "Set it to: postgresql://superset:<password>@postgres:5432/superset"
    )
SQLALCHEMY_DATABASE_URI = _db_url

SQLALCHEMY_EXAMPLES_URI = os.environ.get('EXAMPLES_DATABASE_URL', SQLALCHEMY_DATABASE_URI)

SQLALCHEMY_POOL_SIZE = 10
SQLALCHEMY_POOL_TIMEOUT = 30
SQLALCHEMY_POOL_RECYCLE = 3600

# ==============================================================================
# Redis
# ==============================================================================

REDIS_HOST = os.environ.get('REDIS_HOST', 'redis')
REDIS_PORT = int(os.environ.get('REDIS_PORT', 6379))
REDIS_DB = int(os.environ.get('REDIS_DB', 0))
REDIS_PASSWORD = os.environ.get('REDIS_PASSWORD') or None

REDIS_CELERY_BROKER_DB = int(os.environ.get('REDIS_CELERY_BROKER_DB', 1))
REDIS_CELERY_RESULT_DB = int(os.environ.get('REDIS_CELERY_RESULT_DB', 2))


def _redis_url(db: int) -> str:
    auth = f':{REDIS_PASSWORD}@' if REDIS_PASSWORD else ''
    return f'redis://{auth}{REDIS_HOST}:{REDIS_PORT}/{db}'


CACHE_CONFIG = {
    'CACHE_TYPE': 'RedisCache',
    'CACHE_REDIS_URL': _redis_url(REDIS_DB),
    'CACHE_DEFAULT_TIMEOUT': 300,
}

# ==============================================================================
# Celery — broker and result backend use separate Redis DBs
# ==============================================================================

class CeleryConfig:
    broker_url = _redis_url(REDIS_CELERY_BROKER_DB)
    result_backend = _redis_url(REDIS_CELERY_RESULT_DB)
    task_serializer = 'json'
    result_serializer = 'json'
    accept_content = ['json']
    timezone = 'UTC'

CELERY_CONFIG = CeleryConfig

# ==============================================================================
# Security
# ==============================================================================

_secret_key = os.environ.get('SECRET_KEY', '')
if not _secret_key or _secret_key.startswith('CHANGE_ME'):
    raise RuntimeError(
        "SECRET_KEY is not set or still uses the placeholder value. "
        "Generate one with: openssl rand -base64 42"
    )
SECRET_KEY = _secret_key

_cors_raw = os.environ.get('CORS_ORIGINS', '[]')
try:
    CORS_ORIGINS = json.loads(_cors_raw)
except json.JSONDecodeError:
    CORS_ORIGINS = [_cors_raw] if _cors_raw else []

CORS_RESOURCES = {r'/api/*': {'origins': CORS_ORIGINS}}

# ==============================================================================
# Server
# ==============================================================================

SUPERSET_WEBSERVER_ADDRESS = os.environ.get('SUPERSET_WEBSERVER_ADDRESS', '0.0.0.0')
SUPERSET_WEBSERVER_PORT = int(os.environ.get('SUPERSET_WEBSERVER_PORT', 8088))
SUPERSET_PROTOCOL = os.environ.get('SUPERSET_PROTOCOL', 'https')

SUPERSET_SQLLAB_TIMEOUT = 300
SUPERSET_QUERY_CACHE_ENABLED = True

# ==============================================================================
# Branding
# ==============================================================================

APP_NAME = 'EAOHP'
APP_ICON = '/static/assets/images/eaohp-logo.webp'
APP_ICON_WIDTH = 110
LOGO_TARGET_PATH = '/'

FAVICONS = [
    {"href": "/static/assets/images/eaohp-favicon.ico",       "rel": "icon",             "type": "image/x-icon"},
    {"href": "/static/assets/images/eaohp-favicon-32x32.png", "rel": "icon",             "type": "image/png",  "sizes": "32x32"},
    {"href": "/static/assets/images/eaohp-apple-touch.png",   "rel": "apple-touch-icon", "sizes": "180x180"},
]

# Superset builds THEME_DEFAULT at module load time using APP_NAME / APP_ICON
# before this override file is applied, so the database ends up with the
# default Superset logo. We must redefine the themes explicitly here so the
# SeedSystemThemesCommand writes the correct values on every startup.
THEME_DEFAULT = {
    "token": {
        "brandAppName":    "EAOHP",
        "brandLogoAlt":    "EAOHP",
        "brandLogoUrl":    "/static/assets/images/eaohp-logo.webp",
        "brandLogoMargin": "18px 0",
        "brandLogoHref":   "/",
        "brandLogoHeight": "24px",
        "brandSpinnerUrl": None,
        "brandSpinnerSvg": None,
        "colorPrimary":    "#2893B3",
        "colorLink":       "#2893B3",
        "colorError":      "#e04355",
        "colorWarning":    "#fcc700",
        "colorSuccess":    "#5ac189",
        "colorInfo":       "#66bcfe",
        "fontUrls":        [],
        "fontFamily":      "Inter, Helvetica, Arial, sans-serif",
        "fontFamilyCode":  "'IBM Plex Mono', 'Courier New', monospace",
        "transitionTiming":   0.3,
        "brandIconMaxWidth":  37,
        "fontSizeXS":         "8",
        "fontSizeXXL":        "28",
        "fontWeightNormal":   "400",
        "fontWeightLight":    "300",
        "fontWeightStrong":   "500",
        "fontWeightBold":     "700",
        "colorEditorSelection": "#fff5cf",
    },
    "algorithm": "default",
}

THEME_DARK = {
    **THEME_DEFAULT,
    "token": {
        **THEME_DEFAULT["token"],
        "colorEditorSelection": "#5c4d1a",
    },
    "algorithm": "dark",
}

# ==============================================================================
# Features
# ==============================================================================

FEATURE_FLAGS = {
    'DASHBOARD_NATIVE_FILTERS': True,
    'DASHBOARD_FILTERS_EXPERIMENTAL': True,
    'ALLOW_FULL_CSV_EXPORT': True,
    'ENABLE_EXPLORE_JSON_DATASET_LISTVIEW': True,
    'SQL_TEMPLATING': True,
    'ENABLE_TEMPLATE_PROCESSING': True,
    'EMULATE_MYSQL_FUNCTIONS': True,
}

LOAD_EXAMPLES = os.environ.get('LOAD_EXAMPLES', 'false').lower() == 'true'

# ==============================================================================
# Logging
# ==============================================================================

LOG_LEVEL = os.environ.get('LOG_LEVEL', 'INFO')

LOGGING_CONFIGURATION = {
    'version': 1,
    'disable_existing_loggers': False,
    'formatters': {
        'default': {
            'format': '%(asctime)s [%(levelname)s] [%(filename)s:%(lineno)d] %(message)s',
        },
    },
    'handlers': {
        'console': {
            'class': 'logging.StreamHandler',
            'level': LOG_LEVEL,
            'formatter': 'default',
            'stream': 'ext://sys.stdout',
        },
    },
    'root': {
        'level': LOG_LEVEL,
        'handlers': ['console'],
    },
}

# ==============================================================================
# Email (alerts and reports)
# ==============================================================================

SMTP_HOST = os.environ.get('SMTP_HOST', 'localhost')
SMTP_PORT = int(os.environ.get('SMTP_PORT', 25))
SMTP_MAIL_FROM = os.environ.get('SMTP_MAIL_FROM', 'noreply@superset.local')
SMTP_SSL = os.environ.get('SMTP_SSL', 'false').lower() == 'true'
SMTP_USER = os.environ.get('SMTP_USER') or None
SMTP_PASSWORD = os.environ.get('SMTP_PASSWORD') or None

# ==============================================================================
# Storage
# ==============================================================================

MAX_CONTENT_LENGTH = 16 * 1024 * 1024  # 16 MB
CACHE_DEFAULT_TIMEOUT = 300
ALLOWED_EXTENSIONS = {'xlsx', 'xls', 'csv', 'parquet', 'zip'}
DEFAULT_USER_ROLES = ['Viewer']
DASHBOARD_AUTO_REFRESH_INTERVAL = 5
