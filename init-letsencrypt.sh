#!/bin/bash
# Script de inicialización de certificados Let's Encrypt
# Ejecutar UNA SOLA VEZ en el servidor antes de levantar docker-compose

set -e

DOMAIN="miapp.ejemplo.com"
EMAIL="amsalamancaa@gmail.com"  # Cambia si quieres otro email para notificaciones
STAGING=0  # Poner 1 para pruebas (evita límites de rate de Let's Encrypt)

CERTBOT_CONF="./certbot/conf"
CERTBOT_WWW="./certbot/www"

mkdir -p "$CERTBOT_CONF" "$CERTBOT_WWW"

# Descargar parámetros TLS recomendados
if [ ! -e "$CERTBOT_CONF/options-ssl-nginx.conf" ] || [ ! -e "$CERTBOT_CONF/ssl-dhparams.pem" ]; then
  echo "### Descargando parámetros TLS recomendados ..."
  curl -s https://raw.githubusercontent.com/certbot/certbot/master/certbot-nginx/certbot_nginx/_internal/tls_configs/options-ssl-nginx.conf > "$CERTBOT_CONF/options-ssl-nginx.conf"
  curl -s https://raw.githubusercontent.com/certbot/certbot/master/certbot/certbot/ssl-dhparams.pem > "$CERTBOT_CONF/ssl-dhparams.pem"
fi

# Crear certificado dummy para que nginx pueda arrancar
echo "### Creando certificado dummy para $DOMAIN ..."
mkdir -p "$CERTBOT_CONF/live/$DOMAIN"
openssl req -x509 -nodes -newkey rsa:4096 -days 1 \
  -keyout "$CERTBOT_CONF/live/$DOMAIN/privkey.pem" \
  -out "$CERTBOT_CONF/live/$DOMAIN/fullchain.pem" \
  -subj "/CN=localhost" 2>/dev/null

# Arrancar nginx con el certificado dummy
echo "### Arrancando nginx ..."
docker compose up --force-recreate -d frontend

# Borrar el certificado dummy
echo "### Borrando certificado dummy ..."
rm -rf "$CERTBOT_CONF/live/$DOMAIN"

# Obtener el certificado real de Let's Encrypt
echo "### Solicitando certificado Let's Encrypt para $DOMAIN ..."
STAGING_ARG=""
if [ $STAGING -eq 1 ]; then STAGING_ARG="--staging"; fi

docker compose run --rm certbot certonly --webroot \
  -w /var/www/certbot \
  $STAGING_ARG \
  --email "$EMAIL" \
  -d "$DOMAIN" \
  --rsa-key-size 4096 \
  --agree-tos \
  --force-renewal

# Recargar nginx con el certificado real
echo "### Recargando nginx ..."
docker compose exec frontend nginx -s reload

echo ""
echo "✓ HTTPS configurado correctamente para https://$DOMAIN"
