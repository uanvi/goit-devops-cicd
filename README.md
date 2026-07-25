# goit-devops-cicd

Homework — Docker (lesson-4).

Dockerized Django project with PostgreSQL and Nginx.

## Services

- **web** — Django application (Python 3.12), runs on port 8000
- **db** — PostgreSQL 15 for data storage
- **nginx** — web server, proxies requests to Django on port 80

## Structure

```
.
├── Dockerfile            # Django image
├── docker-compose.yml    # web + db + nginx
├── requirements.txt      # Django, psycopg2
├── manage.py
├── myproject/            # Django project
└── nginx/nginx.conf      # Nginx proxy config
```

## Run

```bash
docker-compose up -d
```

The app is available at http://localhost.

Stop:

```bash
docker-compose down
```
