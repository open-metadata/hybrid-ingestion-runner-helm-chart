{{/*
Expand the name of the chart.
*/}}
{{- define "hybrid-ingestion-runner.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Expand the namespace.
*/}}
{{- define "hybrid-ingestion-runner.namespace" -}}
{{- if .Values.namespaceOverride }}
{{- .Values.namespaceOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $namespace := .Release.Namespace }}
{{- $namespace | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "hybrid-ingestion-runner.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "hybrid-ingestion-runner.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "hybrid-ingestion-runner.labels" -}}
helm.sh/chart: {{ include "hybrid-ingestion-runner.chart" . }}
{{ include "hybrid-ingestion-runner.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.commonLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "hybrid-ingestion-runner.selectorLabels" -}}
app.kubernetes.io/name: {{ include "hybrid-ingestion-runner.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use by the Hybrid Runner
*/}}
{{- define "hybrid-ingestion-runner.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "hybrid-ingestion-runner.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the name of the service account to use by the Ingestion pods
*/}}
{{- define "hybrid-ingestion-runner.ingestionServiceAccountName" -}}
{{- if .Values.config.ingestionPods.serviceAccount.create }}
{{- default (printf "%s-ingestion" (include "hybrid-ingestion-runner.fullname" .)) .Values.config.ingestionPods.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.config.ingestionPods.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Helper function for ECR Registry Helper Service Account Name
*/}}
{{- define "ecr-registry-helper.serviceAccountName" }}
{{- if .Values.ecrRegistryHelper.serviceAccount.create }}
{{- default (printf "%s-ecr" (include "hybrid-ingestion-runner.fullname" .)) .Values.ecrRegistryHelper.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "ecr-registry-helper.fullname" -}}
{{- printf "%s-ecr" (include "hybrid-ingestion-runner.fullname" .)  | trunc 63 | trimSuffix "-" }}
{{- end -}}

{{/*
Helper function to set Argo Workflows Endpoint
*/}}
{{- define "argoWorkflows.endpoint" }}
{{- if .Values.installArgoWorkflows }}
{{- printf "http://argo-workflows-server.%s.svc:2746" .Values.argoWorkflows.namespaceOverride }}
{{- else }}
{{- printf "%s" .Values.config.argoWorkflows.endpoint }}
{{- end }}
{{- end }}

{{/*
Helper functions for server URLs
*/}}
{{- define "hybrid-ingestion-runner.serverUrl" -}}
{{- $config := default (dict) .Values.config -}}
{{- $useSecure := true -}}
{{- if hasKey $config "useSecureProtocols" -}}
{{- $useSecure = get $config "useSecureProtocols" -}}
{{- end -}}
{{- $protocol := ternary "wss" "ws" $useSecure -}}
{{- $serverHost := default "" (get $config "serverHost") -}}
{{- printf "%s://%s" $protocol $serverHost -}}
{{- end }}

{{- define "hybrid-ingestion-runner.serverHostApiUrl" -}}
{{- $config := default (dict) .Values.config -}}
{{- $useSecure := true -}}
{{- if hasKey $config "useSecureProtocols" -}}
{{- $useSecure = get $config "useSecureProtocols" -}}
{{- end -}}
{{- $protocol := ternary "https" "http" $useSecure -}}
{{- $serverHost := default "" (get $config "serverHost") -}}
{{- printf "%s://%s/api" $protocol $serverHost -}}
{{- end }}

{{/*
Whether ingestion runs on Argo Workflows ("true") or on the simpleK8s executor (empty)
*/}}
{{- define "hybrid-ingestion-runner.useArgo" -}}
{{- if or .Values.installArgoWorkflows (ne .Values.config.argoWorkflows.endpoint "") -}}
true
{{- end -}}
{{- end }}

{{/*
Whether the custom ingestion config files are needed ("true" or empty).
With Argo they also carry the restricted security contexts.
*/}}
{{- define "hybrid-ingestion-runner.customConfigEnabled" -}}
{{- if or (((.Values.config).ingestionPods).customConfig).enabled (and (.Values.restrictedPodSecurity).enabled (include "hybrid-ingestion-runner.useArgo" .)) -}}
true
{{- end -}}
{{- end }}

{{/*
Pod and container security contexts required by the "restricted" Pod Security Standard.
restrictedPodSecurityContext takes the UID to run as.
*/}}
{{- define "hybrid-ingestion-runner.restrictedPodSecurityContext" -}}
runAsNonRoot: true
runAsUser: {{ int64 . }}
seccompProfile:
  type: RuntimeDefault
{{- end }}

{{- define "hybrid-ingestion-runner.restrictedContainerSecurityContext" -}}
allowPrivilegeEscalation: false
capabilities:
  drop:
    - ALL
{{- end }}

{{/*
Security contexts of the runner. Explicit values win over the restricted defaults.
*/}}
{{- define "hybrid-ingestion-runner.podSecurityContext" -}}
{{- if .Values.openshift.enabled -}}
runAsNonRoot: true
{{- else if (.Values.restrictedPodSecurity).enabled -}}
{{- $restricted := include "hybrid-ingestion-runner.restrictedPodSecurityContext" 1000 | fromYaml -}}
{{- toYaml (mergeOverwrite $restricted (deepCopy (.Values.podSecurityContext | default dict))) -}}
{{- else -}}
{{- toYaml .Values.podSecurityContext -}}
{{- end -}}
{{- end }}

{{- define "hybrid-ingestion-runner.securityContext" -}}
{{- if .Values.openshift.enabled -}}
allowPrivilegeEscalation: false
capabilities:
  drop:
    - ALL
runAsNonRoot: true
{{- else if (.Values.restrictedPodSecurity).enabled -}}
{{- $restricted := include "hybrid-ingestion-runner.restrictedContainerSecurityContext" . | fromYaml -}}
{{- toYaml (mergeOverwrite $restricted (deepCopy (.Values.securityContext | default dict))) -}}
{{- else -}}
{{- toYaml .Values.securityContext -}}
{{- end -}}
{{- end }}

{{/*
Security contexts of the ECR Registry Helper. Explicit values win over the restricted defaults.
10001 is the non-root user of the default aws-kubectl image.
*/}}
{{- define "ecr-registry-helper.podSecurityContext" -}}
{{- $context := dict -}}
{{- if (.Values.restrictedPodSecurity).enabled -}}
{{- $context = include "hybrid-ingestion-runner.restrictedPodSecurityContext" 10001 | fromYaml -}}
{{- end -}}
{{- toYaml (mergeOverwrite $context (deepCopy (.Values.ecrRegistryHelper.podSecurityContext | default dict))) -}}
{{- end }}

{{- define "ecr-registry-helper.securityContext" -}}
{{- $context := dict -}}
{{- if (.Values.restrictedPodSecurity).enabled -}}
{{- $context = include "hybrid-ingestion-runner.restrictedContainerSecurityContext" . | fromYaml -}}
{{- end -}}
{{- toYaml (mergeOverwrite $context (deepCopy (.Values.ecrRegistryHelper.securityContext | default dict))) -}}
{{- end }}
