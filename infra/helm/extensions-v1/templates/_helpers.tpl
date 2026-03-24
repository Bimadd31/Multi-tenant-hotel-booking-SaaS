{{- define "ext.image" -}}
{{- if .registry -}}
{{ .registry }}/{{ .name }}:{{ .tag }}
{{- else -}}
{{ .name }}:{{ .tag }}
{{- end -}}
{{- end -}}

{{- define "ext.dbEnv" -}}
- name: SPRING_DATASOURCE_URL
  value: "jdbc:postgresql://{{ .Values.global.db.host }}:{{ .Values.global.db.port }}/{{ .Values.global.db.name }}"
- name: SPRING_DATASOURCE_USERNAME
  value: "{{ .Values.global.db.username }}"
- name: SPRING_DATASOURCE_PASSWORD
  value: "{{ .Values.global.db.password }}"
{{- end -}}

{{- define "ext.rabbitEnv" -}}
- name: SPRING_RABBITMQ_HOST
  value: "{{ .host }}"
- name: SPRING_RABBITMQ_PORT
  value: "{{ .port }}"
- name: SPRING_RABBITMQ_USERNAME
  value: "{{ .username }}"
- name: SPRING_RABBITMQ_PASSWORD
  value: "{{ .password }}"
- name: BROKER_TYPE
  value: "rabbitmq"
{{- end -}}
