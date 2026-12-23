FROM elixir:1.20.5-otp-29-alpine

# Needed to compile native dependencies.
RUN apk add --no-cache make gcc musl-dev

RUN adduser -D app && mkdir /app && chown app:app /app
WORKDIR /app
USER app

RUN mix local.hex --force && mix local.rebar --force

COPY --chown=app:app mix.exs mix.lock ./
RUN mix deps.get --check-locked && mix deps.compile && MIX_ENV=test mix deps.compile

COPY --chown=app:app . .
RUN mix compile && MIX_ENV=test mix compile

CMD ["sh", "-c", "mix ecto.setup && mix run --no-halt"]
