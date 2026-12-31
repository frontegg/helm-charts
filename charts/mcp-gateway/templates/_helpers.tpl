{{/*
Expand the name of the chart.
*/}}
{{- define "name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 47 chars to leave room for suffixes like -auth, -gw, -test-connection (up to 16 chars).
This ensures the final resource name stays within Kubernetes' 63-character DNS label limit.
If release name contains chart name it will be used as a full name.
*/}}
{{- define "fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 47 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 47 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 47 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "chartName" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "commonLabels" -}}
helm.sh/chart: {{ include "chartName" . }}
{{ include "selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "selectorLabels" -}}
app.kubernetes.io/name: {{ include "name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Registry both images come from. .Values.imageRegistry is "dockerhub" or "aws" for Frontegg's own
registries; any other non-empty value is the customer's mirror (registry and namespace).
*/}}
{{- define "imageRegistry" -}}
{{- $registries := dict
    "dockerhub" "docker.io/fronteggcustomers"
    "aws" "527305576865.dkr.ecr.us-east-1.amazonaws.com/docker-hub/frontegg" -}}
{{- $value := "" -}}
{{- if kindIs "string" .Values.imageRegistry -}}
{{- $value = .Values.imageRegistry | trim | trimSuffix "/" -}}
{{- end -}}
{{- if not $value -}}
{{- fail "imageRegistry must be dockerhub, aws or your registry (e.g. registry.example.com/frontegg)" -}}
{{- end -}}
{{- get $registries $value | default $value -}}
{{- end }}

{{/*
Container image for a component: its `repository` when set, otherwise
<registry>/<image name>, tagged with its `tag` or the chart's appVersion.
Usage: include "componentImage" (dict "root" . "component" .Values.mcpGw "name" "hybrid-agen-co-gw")
*/}}
{{- define "componentImage" -}}
{{- $repository := .component.repository -}}
{{- if not $repository -}}
{{- $repository = printf "%s/%s" (include "imageRegistry" .root) .name -}}
{{- end -}}
{{- printf "%s:%s" $repository (.component.tag | default .root.Chart.AppVersion) -}}
{{- end }}

{{/*
Convert camelCase to UPPER_SNAKE_CASE
*/}}
{{- define "toEnvVarName" -}}
{{- $result := regexReplaceAll "([a-z0-9])([A-Z])" . "${1}_${2}" -}}
{{- $result | upper -}}
{{- end }}

{{/*
Stops the install when env.cryptoKey is missing or is not a 32-byte AES-256 key, instead of failing in
the pods. The chart can't read existingSecret, so a key that comes from there is not checked.
Other env names that become CRYPTO_KEY are rejected when they have a value: they would skip this check,
and override the key or the Secret. The deployments leave empty values out.
*/}}
{{- define "validateCryptoKey" -}}
{{- range $name, $value := .Values.env -}}
{{- if and (ne $name "cryptoKey") (eq (include "toEnvVarName" $name) "CRYPTO_KEY") (ne (toString $value) "") -}}
{{- fail (printf "env.%s sets CRYPTO_KEY too. Rename it to env.cryptoKey and keep its value" $name) -}}
{{- end -}}
{{- end -}}
{{- $cryptoKey := get .Values.env "cryptoKey" -}}
{{- if not (kindIs "string" $cryptoKey) -}}
{{- fail (printf "env.cryptoKey must be a string, but it is %s. Put the key in quotes" (kindOf $cryptoKey)) -}}
{{- end -}}
{{- if $cryptoKey -}}
{{- if ne (len $cryptoKey) 32 -}}
{{- fail (printf "env.cryptoKey must be exactly 32 bytes, but it has %d. Generate one with: openssl rand -hex 16" (len $cryptoKey)) -}}
{{- end -}}
{{- else if not .Values.existingSecret -}}
{{- fail "env.cryptoKey is required. Generate one with: openssl rand -hex 16. Set it under env, or as CRYPTO_KEY in the Secret that existingSecret names" -}}
{{- end -}}
{{- end }}

{{/*
envFrom block loading a pre-existing Secret (.Values.existingSecret) into the
container. Renders nothing when unset.
*/}}
{{- define "secretEnvFrom" -}}
{{- with .Values.existingSecret -}}
envFrom:
  - secretRef:
      name: {{ . }}
{{- end -}}
{{- end -}}
