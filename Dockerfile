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

# 4. Build application (Composer, assets)
RUN cp -r assets public/ \
    && composer install --no-dev --no-interaction --optimize-autoloader \
    && composer clear-cache \
    && rm -rf .git .gitignore .dockerignore tests docs *.md LICENSE

# 5. OPENSHIFT CRITICAL FIX: Apache Ports and Configurations
# Ensure directories exist
RUN mkdir -p /var/run/apache2 /var/lock/apache2 /var/log/apache2

# Force Apache to listen on 8080 and fix ServerName warning
RUN echo "Listen 8080" > /etc/apache2/ports.conf \
    && echo "ServerName localhost" >> /etc/apache2/apache2.conf

# Set up VirtualHost for 8080
RUN echo '<VirtualHost *:8080>\n\
  DocumentRoot /var/www/html/public\n\
  <Directory /var/www/html/public>\n\
    Options Indexes FollowSymLinks\n\
    AllowOverride All\n\
    Require all granted\n\
  </Directory>\n\
  ErrorLog ${APACHE_LOG_DIR}/error.log\n\
  CustomLog ${APACHE_LOG_DIR}/access.log combined\n\
</VirtualHost>' > /etc/apache2/sites-available/000-default.conf

# 6. OPENSHIFT CRITICAL FIX: Permissions (Group 0 access)
# OpenShift uses a random UID but assigns it to group 0 (root).
# Giving group 0 the same permissions as the user (g=u) solves all access issues.
RUN chgrp -R 0 /var/www/html /var/run/apache2 /var/lock/apache2 /var/log/apache2 \
    && chmod -R g=u /var/www/html /var/run/apache2 /var/lock/apache2 /var/log/apache2

# Expose port 8080 instead of 80
EXPOSE 8080

# Switch to non-root user (OpenShift will override this, but it's best practice)
USER 1001