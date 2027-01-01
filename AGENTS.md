# Maintenance
Use the existing checkout. Keep user-facing docs in Persian and technical identifiers in English.
Never commit .env, rendered configuration, backups, certificates or image archives.
Preserve Matrix server_name, signing key, PostgreSQL cluster and encryption secrets.
Keep only HTTPS published and test isolation, recovery and image integrity on a disposable instance.
Run tests/config-validation.sh with the locked linux/amd64 images present. Run tests/integration-test.sh
on an initialized stack. Only use --create-test-user on a disposable installation.
Review official release notes, image digests and migration requirements before changing pins.
Keep helper images and images.lock synchronized with compose.yaml.
