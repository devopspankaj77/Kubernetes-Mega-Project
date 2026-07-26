{{/*
FILE: helm/webapp-platform/templates/_helpers.tpl
PURPOSE: Shared, reusable template snippets — Helm's equivalent of not
repeating yourself across every template file. Every other template in
this chart calls these instead of hand-rolling label blocks / names
inline, so a labeling-convention change happens in exactly one place.
*/}}

{{/* Base chart name, allowing override via .Values.nameOverride */}}
{{- define "webapp-platform.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/* Fully qualified app name, used as a resource name prefix where needed */}}
{{- define "webapp-platform.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s" (include "webapp-platform.name" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{/* Standard, recommended Kubernetes labels — applied to every resource */}}
{{- define "webapp-platform.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: webapp-platform
{{- range $k, $v := .Values.global.labels }}
{{ $k }}: {{ $v | quote }}
{{- end }}
{{- end -}}

{{/* Per-component selector labels — kept SEPARATE from the full labels
block above because Kubernetes selector fields (Service.spec.selector,
Deployment.spec.selector) must be IMMUTABLE for the lifetime of the
resource; helm.sh/chart in the full labels block changes every chart
version bump, which would break a Deployment's own selector if it were
included there instead of here. */}}
{{- define "webapp-platform.selectorLabels" -}}
app.kubernetes.io/name: {{ .component }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
{{- end -}}

{{/* Full image reference: registry/repository:tag */}}
{{- define "webapp-platform.image" -}}
{{- printf "%s/%s:%s" .root.Values.global.imageRegistry .repository .tag -}}
{{- end -}}
