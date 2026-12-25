// Lets node run the TypeScript logic tests: imports there have no extension.
import { registerHooks } from 'node:module';
registerHooks({ resolve: (s, c, n) => { try { return n(s, c); } catch (e) { if (s.startsWith('.')) return n(s + '.ts', c); throw e; } } });
