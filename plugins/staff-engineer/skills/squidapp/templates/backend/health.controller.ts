import { Controller, Get } from '@nestjs/common';

// Liveness probe for uptime monitors. In production the backend sits behind the /api
// route (App Platform strips the prefix), so this answers at <app-url>/api/health.
@Controller('health')
export class HealthController {
  @Get()
  check() {
    return { status: 'ok' };
  }
}
