FROM httpd:2.4-bookworm

COPY openssl-legacy.cnf /etc/ssl/openssl-legacy.cnf

RUN sed -E -i 's/^#(LoadModule (ssl|socache_shmcb|headers|proxy|proxy_http|deflate|unique_id)_module )/\1/' /usr/local/apache2/conf/httpd.conf \
    && sed -i 's/^Listen 80/#Listen 80/' /usr/local/apache2/conf/httpd.conf \
    && printf '\nServerName localhost\nIncludeOptional conf/extra/site.conf\n' >> /usr/local/apache2/conf/httpd.conf
