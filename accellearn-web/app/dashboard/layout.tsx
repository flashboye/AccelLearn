// app/dashboard/layout.tsx
'use client'
import { usePathname } from 'next/navigation'
import Link from 'next/link'
import styles from './dashboard.module.css'

const navItems = [
  { href: '/dashboard', label: 'Overview', icon: '📊' },
  { href: '/dashboard/profile', label: 'Profile', icon: '👤' },
  { href: '/dashboard/purchases', label: 'Purchases', icon: '🧾' },
]

export default function DashboardLayout({ children }: { children: React.ReactNode }) {
  const pathname = usePathname()

  return (
    <div className={styles.layout}>
      <aside className={styles.sidebar}>
        {navItems.map((item) => (
          <Link
            key={item.href}
            href={item.href}
            className={`${styles.sidebarLink} ${pathname === item.href ? styles.sidebarLinkActive : ''}`}
          >
            <span>{item.icon}</span>
            <span>{item.label}</span>
          </Link>
        ))}
      </aside>
      <div className={styles.content}>{children}</div>
    </div>
  )
}
