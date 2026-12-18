{{- define "framefeed.image" -}}
{{- $digest := default .root.Values.image.digest .digest -}}
{{- if not (regexMatch "^sha256:[a-f0-9]{64}$" $digest) -}}
{{- fail "A valid sha256 image digest is required" -}}
{{- end -}}
{{- printf "%s@%s" .root.Values.image.repository $digest -}}
{{- end -}}


{{- define "framefeed.envFrom" -}}
- configMapRef:
    name: {{ .Values.configMapName }}
- secretRef:
    name: {{ .Values.secretName }}
{{- end -}}


{{- define "framefeed.probes" -}}
startupProbe:
  httpGet:
    path: /health
    port: http
  periodSeconds: 5
  failureThreshold: 30
  timeoutSeconds: 3

readinessProbe:
  httpGet:
    path: /ready
    port: http
  initialDelaySeconds: 5
  periodSeconds: 10
  timeoutSeconds: 5
  failureThreshold: 3

livenessProbe:
  httpGet:
    path: /health
    port: http
  initialDelaySeconds: 15
  periodSeconds: 20
  timeoutSeconds: 5
  failureThreshold: 3
{{- end -}}


{{- define "framefeed.securityContext" -}}
allowPrivilegeEscalation: false
runAsNonRoot: true
runAsUser: 10001
capabilities:
  drop:
    - ALL
seccompProfile:
  type: RuntimeDefault
{{- end -}}