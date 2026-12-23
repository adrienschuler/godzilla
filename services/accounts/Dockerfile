FROM ruby:4.0-alpine@sha256:2683bb75460193a2a7c3bb63189929587a224bcdeeb01247361350a588969208 AS build
RUN apk add --no-cache build-base
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle config set without 'development test' && bundle install

FROM ruby:4.0-alpine@sha256:2683bb75460193a2a7c3bb63189929587a224bcdeeb01247361350a588969208
RUN apk add --no-cache libgcc libstdc++
WORKDIR /app
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY Gemfile Gemfile.lock app.rb config.ru ./
USER 65532
EXPOSE 8081
CMD ["bundle", "exec", "puma", "-p", "8081", "-e", "production"]
