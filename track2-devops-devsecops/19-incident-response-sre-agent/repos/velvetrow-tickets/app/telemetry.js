// Must run before anything loads http. Every request and every call between services becomes one trace.
const { version } = require('./version.json');
if (process.env.APPLICATIONINSIGHTS_CONNECTION_STRING) {
  process.env.OTEL_RESOURCE_ATTRIBUTES = `service.name=${process.env.ROLE},service.version=${version}`;
  require('@azure/monitor-opentelemetry').useAzureMonitor({ tracesPerSecond: 0, samplingRatio: 1 });
  // Keep everything: this is a small lab. Without tracesPerSecond: 0, the library keeps about 5 a second and ignores samplingRatio.
}
