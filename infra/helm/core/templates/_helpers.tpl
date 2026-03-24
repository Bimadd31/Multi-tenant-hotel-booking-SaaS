{{/*
Expand the image reference for a service.
Usage: {{ include "hotel.image" (dict "registry" .Values.global.imageRegistry "name" .Values.bookingService.image "tag" .Values.global.imageTag) }}
*/}}
{{- define "hotel.image" -}}
{{- if .registry -}}
{{ .registry }}/{{ .name }}:{{ .tag }}
{{- else -}}
{{ .name }}:{{ .tag }}
{{- end -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "hotel.labels" -}}
app.kubernetes.io/managed-by: Helm
app.kubernetes.io/part-of: hotel-saas
{{- end -}}

{{/*
DB env vars shared by all services
*/}}
{{- define "hotel.dbEnv" -}}
- name: SPRING_DATASOURCE_URL
  value: "jdbc:postgresql://{{ .Values.global.db.host }}:{{ .Values.global.db.port }}/{{ .Values.global.db.name }}"
- name: SPRING_DATASOURCE_USERNAME
  value: "{{ .Values.global.db.username }}"
- name: SPRING_DATASOURCE_PASSWORD
  value: "{{ .Values.global.db.password }}"
{{- end -}}
