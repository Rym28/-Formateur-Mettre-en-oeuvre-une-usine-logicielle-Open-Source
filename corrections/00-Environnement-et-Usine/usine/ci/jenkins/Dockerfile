# ==============================================================================
# Jenkins de l'usine : contrôleur qui exécute lui-même les builds (étiquette « docker »).
# Simplification assumée pour la formation (une seule machine) ; en production, les
# builds tournent sur des agents séparés.
# Outils attendus par le Jenkinsfile de Padel365 : Maven, Docker (CLI), Trivy, Cosign, yq, git.
# ==============================================================================
FROM jenkins/jenkins:2.580.3-lts-jdk21

USER root
ARG TRIVY_VERSION=0.76.2
ARG COSIGN_VERSION=3.1.4
ARG YQ_VERSION=4.47.2
RUN apt-get update -q \
 && apt-get install -y -q --no-install-recommends maven ca-certificates curl gnupg \
 && install -m 0755 -d /etc/apt/keyrings \
 && curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc \
 && echo "deb [signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" > /etc/apt/sources.list.d/docker.list \
 && apt-get update -q && apt-get install -y -q --no-install-recommends docker-ce-cli docker-buildx-plugin \
 && curl -fsSL -o /tmp/trivy.deb "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-64bit.deb" \
 && curl -fsSL -o /tmp/cosign.deb "https://github.com/sigstore/cosign/releases/download/v${COSIGN_VERSION}/cosign_${COSIGN_VERSION}_amd64.deb" \
 && dpkg -i /tmp/trivy.deb /tmp/cosign.deb \
 && curl -fsSL -o /usr/local/bin/yq "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_amd64" \
 && chmod 0755 /usr/local/bin/yq \
 && rm -rf /var/lib/apt/lists/* /tmp/*.deb
USER jenkins

COPY plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt
COPY casc.yaml /usr/share/jenkins/ref/casc.yaml
