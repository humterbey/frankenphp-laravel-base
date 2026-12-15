# FrankenPHP + PHP 8.5 (Debian trixie) with the PHP extensions a Laravel project usually needs,
# already compiled. Compiling ext-mongodb alone takes several minutes; projects that start FROM this
# image skip that on every deploy.
#
# Contents: mongodb, redis, igbinary (PECL, pinned) and exif, pdo_mysql, pcntl, gmp, bcmath, zip,
# intl, sockets (bundled), plus Composer 2 with git / unzip. Nothing project specific: no ini
# settings, no supervisor, no application code. opcache is part of PHP 8.5 itself.
ARG FRANKENPHP_TAG=1-php8.5-trixie
FROM dunglas/frankenphp:${FRANKENPHP_TAG}

# Pinned extension versions: the latest stable releases on PECL (igbinary has no final 3.2.17 yet).
ARG MONGODB_VERSION=2.5.10
ARG REDIS_VERSION=6.3.0
ARG IGBINARY_VERSION=3.2.17RC1

ENV DEBIAN_FRONTEND=noninteractive

# Build tools and headers stay in the image on purpose: a project can add one more extension with
# a single `pecl install` / `docker-php-ext-install` line without reinstalling the toolchain.
RUN apt-get update && apt-get install -y --no-install-recommends \
        autoconf \
        build-essential \
        pkg-config \
        ca-certificates \
        curl \
        git \
        unzip \
        libssl-dev \
        libgmp-dev \
        libzip-dev \
        libicu-dev \
    && rm -rf /var/lib/apt/lists/*

RUN pecl install "mongodb-${MONGODB_VERSION}" \
                 "redis-${REDIS_VERSION}" \
                 "igbinary-${IGBINARY_VERSION}" \
    && docker-php-ext-enable mongodb redis igbinary \
    && docker-php-ext-install -j"$(nproc)" exif pdo_mysql pcntl gmp bcmath zip intl sockets \
    && rm -rf /tmp/pear

COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer

# The build fails here if an extension did not load, instead of a project finding out at runtime.
RUN set -e; \
    for extension in mongodb redis igbinary exif pdo_mysql pcntl gmp bcmath zip intl sockets; do \
        php -r "exit(extension_loaded('${extension}') ? 0 : 1);" \
            || { echo "missing PHP extension: ${extension}"; exit 1; }; \
    done; \
    php -v; php -r 'echo "mongodb ", phpversion("mongodb"), ", redis ", phpversion("redis"), ", igbinary ", phpversion("igbinary"), PHP_EOL;'; \
    composer --version
