import { createRoot } from 'react-dom/client'
import { BrowserRouter } from 'react-router'
import App from './App'
import './index.css'

// Sin <StrictMode>: su doble montaje en dev abre y cierra el canal de Realtime
// dos veces seguidas y rompe Presence.
createRoot(document.getElementById('root')!).render(
  <BrowserRouter>
    <App />
  </BrowserRouter>,
)
