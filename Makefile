.PHONY: up down logs reset test test-contracts test-indexer test-api

up:
	docker compose up -d

down:
	docker compose down

logs:
	docker compose logs -f

reset:
	docker compose down -v && docker compose up -d

# Tests run on this machine, inside containers.
test: test-contracts test-indexer test-api

test-contracts:
	docker compose run --rm --build --no-deps hardhat-node npm test

test-indexer:
	docker compose up -d --wait postgres
	docker compose run --rm --build --no-deps indexer mix test

test-api:
	docker compose run --rm api-test
