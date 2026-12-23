FROM elixir:1.20.5-otp-29-slim

# The slim image has no CA certificates, which Hex needs to verify TLS.
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates \
  && rm -rf /var/lib/apt/lists/*

RUN useradd --create-home app && mkdir /app && chown app:app /app
WORKDIR /app
USER app

RUN mix local.hex --force && mix local.rebar --force

COPY --chown=app:app mix.exs mix.lock ./
RUN mix deps.get && mix deps.compile && MIX_ENV=test mix deps.compile

COPY --chown=app:app . .
RUN mix compile && MIX_ENV=test mix compile

CMD ["mix", "run", "--no-halt"]
