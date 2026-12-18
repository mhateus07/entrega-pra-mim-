import { defineConfig } from 'vitest/config'
import { fileURLToPath } from 'node:url'

export default defineConfig({
  resolve: { alias: { '@': fileURLToPath(new URL('./src', import.meta.url)) } },
  // Os testes de integração dividem o mesmo MySQL: os arquivos rodam em série
  // para um não disputar conexão e lock com o outro.
  test: { environment: 'node', include: ['tests/**/*.test.ts'], fileParallelism: false },
})
