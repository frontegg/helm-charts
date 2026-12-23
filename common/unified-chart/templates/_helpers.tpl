{{/* Github repo service name */}}
{{- define "githubrepo.name" -}}
{{- required "I need Github repository name if progressive delivery enabled: .Values.repoName must be set" .Values.repoName }}
{{- end -}}

{{/* Just the name */}}
{{- define "name" -}}
{{- required "I cant live without a name: .Values.name must be set" .Values.name }}{{ include "suffix" . }}
{{- end -}}

{{/* Just the container name */}}
{{- define "container.name" -}}
{{- required "I cant live without a name: .Values.name must be set" .Values.name }}
{{- end -}}

{{- define "web.container.name" -}}
{{- if .Values.web.containerName }}
{{- tpl .Values.web.containerName $ }}
{{- else }}
{{- include "container.name" $ }}
{{- end }}
{{- end -}}

{{- define "worker.container.name" -}}
{{- if .Values.worker.containerName }}
{{- tpl .Values.worker.containerName $ }}
{{- else }}
{{- include "container.name" $ }}
{{- end }}
{{- end -}}

{{- define "hp.container.name" -}}
{{- if .Values.hp.containerName }}
{{- tpl .Values.hp.containerName $ }}
{{- else }}
{{- include "container.name" $ }}
{{- end }}
{{- end -}}

{{/* calculate the suffix */}}
{{- define "suffix" -}}
{{- with .Values.nameSuffix -}}
-{{ . | trunc 10 }}
{{- end -}}
{{- end -}}

{{/* kubernetes web service name */}}
{{- define "web.name" -}}
{{ include "name" . }}-web
{{- end -}}

{{/* kubernetes worker service name */}}
{{- define "worker.name" -}}
{{ include "name" . }}-worker
{{- end -}}

{{/* kubernetes high priority service name */}}
{{- define "hp.name" -}}
{{ include "name" . }}-hp
{{- end -}}

{{/* Some services include fullname in their values */}}
{{- define "fullname" -}}
{{ include "name" . }}
{{- end -}}

{{/* Create chart name and version as used by the chart label. */}}
{{- define "unified.chart" -}}
{{- printf "%s-%s" "unified-chart" .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/* inject env variables directly */}}
{{- define "container.env" -}}
{{- range $envVar := .env }}
- name: {{ required "envVar.name required" $envVar.name | quote }}
  value: {{ required "envVar.value required" $envVar.value | quote }}
{{- end }}
{{- end -}}

{{- define "externalsecret.volumemount" -}}
- name: secret-volume
  mountPath: {{ .Values.externalSecret.mountPath }}
  subPath: {{ .Values.externalSecret.subPath }}
{{- end -}}

{{/* general labels for resources not related to web/hp/worker */}}
{{- define "labels" -}}
helm.sh/chart: {{ include "unified.chart" . }}
app.frontegg.io/version: {{ .Chart.Version | quote }}
app.frontegg.io/managed-by: {{ .Release.Service }}
app.frontegg.com/team: {{ required "Every service needs to have responsible parents. .Values.team is required." .Values.team }}
app.frontegg.com/appVersion: {{ include "appVersion" . | quote }}
{{- end -}}

{{- define "web.labels" -}}
app.frontegg.com/team: {{ required ".Values.team is required" .Values.team }}
app.frontegg.com/appVersion: {{ include "appVersion" . | quote }}
{{- with .Values.web.labels }}
{{ toYaml . }}
{{- end }}
{{ include "web.selector.labels" . }}
{{- end -}}

{{/* Selector labels */}}
{{- define "web.selector.labels" -}}
app.frontegg.com/name: {{ include "name" . }}-web
{{- end -}}

{{- define "scrape.labels" }}
{{- toYaml .Values.defaults.scrape.labels }}
{{- end }}

{{- define "job.labels" -}}
app.frontegg.com/name: {{ include "name" . }}-job
app.frontegg.com/instance: {{ .Release.Name }}
app.frontegg.com/team: {{ required ".Values.team is required" .Values.team }}
{{- end -}}

{{- define "cronjob.labels" -}}
app.frontegg.com/name: {{ include "name" . }}-cronjob
app.frontegg.com/instance: {{ .Release.Name }}
app.frontegg.com/team: {{ required ".Values.team is required" .Values.team }}
{{- end -}}

{{- define "worker.labels" -}}
app.frontegg.com/team: {{ required ".Values.team is required" .Values.team }}
app.frontegg.com/appVersion: {{ include "appVersion" . | quote }}
{{- with .Values.worker.labels }}
{{ toYaml . }}
{{- end }}
{{ include "worker.selector.labels" . }}
{{- end -}}

{{- define "worker.selector.labels" -}}
app.frontegg.com/name: {{ include "name" . }}-worker
{{- end -}}

{{- define "appVersion" -}}
{{ required "NEED APPVERSION: .Values.appVersion is required cant run without it" .Values.appVersion }}
{{- end -}}

{{- define "secret.name" -}}
{{- $text := .Values.externalSecret.text | default "" -}}
{{- $data := .Values.externalSecret.data | default dict -}}
{{- $schema := dict "text" $text "data" $data | toYaml -}}
{{- $hash := $schema | sha256sum | trunc 16 -}}
{{- $base := printf "%s-%s" (include "name" .) (include "appVersion" .) | trunc 236 | trimSuffix "-" | trimSuffix "." -}}
{{- printf "%s-%s" $base $hash -}}
{{- end -}}

{{/*
Common labels includes HP selector.labels
*/}}
{{- define "hp.labels" -}}
app.frontegg.com/team: {{ .Values.team }}
helm.sh/chart: {{ include "unified.chart" . }}
app.frontegg.io/version: {{ .Chart.Version | quote }}
app.frontegg.io/managed-by: {{ .Release.Service }}
app.frontegg.com/appVersion: {{ include "appVersion" . | quote }}
{{ include "hp.selector.labels" . }}
{{- end -}}

{{/*
Selector labels for high priority pods
*/}}
{{- define "hp.selector.labels" -}}
app.frontegg.com/name: {{ include "name" . }}-hp
{{- end -}}

{{- define "keda.annotations" -}}
{{- if .Values.keda.annotations }}
{{- .Values.keda.annotations | toYaml }}
{{- end }}
{{- end -}}

{{- define "calculate.pod.annotations" -}}
{{- with .podAnnotations }}
{{- toYaml . }}
{{- end }}
{{- end -}}

{{/* service account name from values or generate it */}}
{{- define "service.account.name" -}}
{{ .Values.serviceAccount.nameOverride | default (include "name" . )}}
{{- end -}}

{{/* validations */}}
{{- define "validate.role.bindings" }}
{{- $rolekind := (.Values.role.kind | lower) }}
{{- if and (ne .Values.role.kind "Role") (ne .Values.role.kind "ClusterRole") }}
{{- fail ".Values.role.kind must be Role/ClusterRole" }}
{{- end }}
{{- end }}

{{- define "validate.ports" }}
{{- if not .ports }}
{{- fail "ports are required" }}
{{- end }}
{{- end }}

{{- define "fail.if.empty" }}
{{- if not . -}}
{{- fail "nil value provided - check your values" }}
{{- end }}
{{- end }}

{{/* Gateway API header modifier from a dict of set / add (name: value) and remove (list) */}}
{{- define "httpRoute.headerModifier" -}}
{{- $modifier := dict }}
{{- range $operation := list "set" "add" }}
{{- $headers := list }}
{{- range $headerName, $headerValue := index $ $operation }}
{{- $headers = append $headers (dict "name" $headerName "value" $headerValue) }}
{{- end }}
{{- if $headers }}
{{- $_ := set $modifier $operation $headers }}
{{- end }}
{{- end }}
{{- with $.remove }}
{{- $_ := set $modifier "remove" . }}
{{- end }}
{{- toYaml $modifier }}
{{- end -}}

{{- define "topology.spread.constraints" -}}
{{- $autoscaling := .component.autoscaling }}
{{- $minReplicas := ternary $autoscaling.minReplicas .component.replicaCount $autoscaling.enabled | int }}
{{- $defaultMaxSkew := div $minReplicas 3 | max 1 | min 3 }}
{{- $constraints := list }}
{{- range .component.topologySpreadConstraints }}
{{- $constraints = append $constraints (merge (dict) . (dict "maxSkew" $defaultMaxSkew)) }}
{{- end }}
{{- tpl (toYaml $constraints) .top }}
{{- end -}}
