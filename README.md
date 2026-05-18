# Amurva Web

Rails 8 приложение — анонимный текстовый чат (pet, RU/BY).

## Документация и ADR

https://github.com/fooooxmr/amurva — vision, product spec, ADR, agents.

## Локальный запуск

```bash
# из корня docs-репо (если есть docker-compose.yml)
docker compose up -d

cd web
cp .env.example .env
bundle install
bin/rails db:prepare
bin/dev
```

## Deploy

Yandex Cloud + Kamal 2 — см. docs-репо `docs/adr/0009-yandex-cloud-hosting.md`.

## CI

GitHub Actions: `.github/workflows/ci.yml` (Brakeman, RuboCop).
