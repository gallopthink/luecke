# syntax=docker/dockerfile:1
# Production image for Lücke: Puma behind Thruster, Solid Queue running inside Puma (SOLID_QUEUE_IN_PUMA=1).
# Build: docker build -t lucke .      Run: see docker-compose.yml or README.md.
ARG RUBY_VERSION=3.3.6
FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base

WORKDIR /rails

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libpq5 libyaml-0-2 && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Thruster listens on HTTP_PORT (unprivileged, so the container can run as non-root) and starts Puma on port 3000.
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    SOLID_QUEUE_IN_PUMA="1" \
    HTTP_PORT="8080"

FROM base AS build

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libyaml-dev libpq-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

COPY Gemfile Gemfile.lock .ruby-version ./
# Gemfile.lock pins the Bundler version (BUNDLED WITH); install exactly that one so the build does not depend on auto-switching.
RUN gem install bundler -v "$(tail -n 1 Gemfile.lock | tr -d ' ')" --no-document && \
    bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

COPY . .

RUN bundle exec bootsnap precompile app/ lib/

# Asset precompilation needs no database and no runtime environment (APP_HOST is exempt when SECRET_KEY_BASE_DUMMY is set).
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

FROM base

COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails

RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash && \
    chown -R rails:rails db log storage tmp
USER 1000:1000

ENTRYPOINT ["/rails/bin/docker-entrypoint"]

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD curl -fsS "http://127.0.0.1:${HTTP_PORT}/up" || exit 1
CMD ["./bin/thrust", "./bin/rails", "server"]
