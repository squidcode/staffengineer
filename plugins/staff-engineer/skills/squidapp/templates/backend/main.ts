// New Relic is preloaded by start.sh, before this file loads — never import it here.
import { NestFactory } from '@nestjs/core';
import { Logger } from 'nestjs-pino';
import { AppModule } from './app.module';
import { corsOrigins, hsts } from './http-security';

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { bufferLogs: true });
  app.useLogger(app.get(Logger)); // pino — structured logs NR forwards when enabled
  // CORS for the origins in CORS_ORIGINS only (dev: the frontend's https://<app>.local).
  // credentials: the frontend sends its cookies (fetch credentials: 'include').
  const origins = corsOrigins();
  if (origins.length) app.enableCors({ origin: origins, credentials: true });
  app.use(hsts); // Strict-Transport-Security in production, never on localhost / *.local
  await app.listen(process.env.PORT ?? 3000);
}
void bootstrap();
