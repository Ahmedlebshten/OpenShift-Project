# 1. Use the official PHP 8.3 Apache base image
FROM php:8.3-apache

WORKDIR /var/www/html

# 2. Install system dependencies and PHP extensions
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    unzip \
    libpng-dev \
    libjpeg-dev \
    libfreetype6-dev \
    libzip-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) gd pdo pdo_mysql zip \
    && apt-get remove -y libpng-dev libjpeg-dev libfreetype6-dev libzip-dev \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* \
    && a2enmod rewrite

# Copy Composer from the official image
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# 3. Copy application files
COPY . .

# 4. Critical permissions adjustment for OpenShift compatibility
# OpenShift runs containers with a random UID, but always in group 0 (root group)
RUN cp -r assets public/ \
    && composer install --no-dev --no-interaction --optimize-autoloader \
    && composer clear-cache \
    && rm -rf .git .gitignore .dockerignore tests docs *.md LICENSE \
    && chown -R www-data:www-data /var/www/html \
    && chmod -R g+w /var/www/html/public /var/www/html/vendor \
    && chgrp -R 0 /var/www/html && chmod -R g=u /var/www/html

# 5. Switch port to 8080 (Non-root) and update Apache configuration
RUN sed -i 's/80/8080/g' /etc/apache2/sites-available/000-default.conf /etc/apache2/ports.conf && \
    rm /etc/apache2/sites-available/000-default.conf && \
    printf '<VirtualHost *:8080>\n  DocumentRoot /var/www/html/public\n  <Directory /var/www/html/public>\n    Options Indexes FollowSymLinks\n    AllowOverride All\n    Require all granted\n  </Directory>\n</VirtualHost>' > /etc/apache2/sites-available/000-default.conf

# 6. Allow Apache to work with logs and run directories without root privileges
RUN chmod -R 777 /var/run/apache2 /var/log/apache2 /var/lock/apache2

# Expose port 8080 instead of 80
EXPOSE 8080

# Default non-root user (OpenShift will override this, but ensures no root is needed)
USER 1001