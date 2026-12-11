import { Route, Routes } from 'react-router'
import BillPage from './pages/BillPage'
import Home from './pages/Home'

export default function App() {
  return (
    <Routes>
      <Route path="/" element={<Home />} />
      <Route path="/t/:code" element={<BillPage />} />
      <Route path="*" element={<Home />} />
    </Routes>
  )
}
