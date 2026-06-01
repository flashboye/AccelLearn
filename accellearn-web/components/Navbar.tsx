// components/Navbar.tsx
'use client'
import { useState, useRef, useEffect } from 'react'
import Link from 'next/link'
import Image from 'next/image'
import { usePathname, useRouter } from 'next/navigation'
import { useAuth } from '@/lib/auth-context'
import styles from './Navbar.module.css'

export default function Navbar() {
  const { user, profile, loading, signOut } = useAuth()
  const pathname = usePathname()
  const router = useRouter()
  const [dropdownOpen, setDropdownOpen] = useState(false)
  const [mobileOpen, setMobileOpen] = useState(false)
  const dropdownRef = useRef<HTMLDivElement>(null)

  // Close dropdown on outside click
  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (dropdownRef.current && !dropdownRef.current.contains(e.target as Node)) {
        setDropdownOpen(false)
      }
    }
    document.addEventListener('mousedown', handler)
    return () => document.removeEventListener('mousedown', handler)
  }, [])

  // Close mobile menu on route change
  useEffect(() => {
    setMobileOpen(false)
  }, [pathname])

  const isActive = (path: string) => pathname === path

  const handleSignOut = async () => {
    setDropdownOpen(false)
    await signOut()
    router.push('/login')
  }

  const navLinks = [
    { href: '/', label: 'Home' },
    { href: '/premium', label: 'Premium' },
    { href: '/courses', label: 'Courses' },
    { href: '/projects', label: 'Projects' },
    { href: '/download', label: 'Download' },
    { href: '/#about', label: 'About Us' },
  ]

  const initial = profile?.name?.charAt(0)?.toUpperCase() || user?.email?.charAt(0)?.toUpperCase() || 'U'

  return (
    <nav className={styles.nav}>
      <div className={styles.inner}>
        {/* Logo */}
        <Link href="/" className={styles.logo}>
          <Image src="/logo.png" alt="AccelLearn" width={36} height={36} className={styles.logoImg} />
          AccelLearn
        </Link>

        {/* Desktop Links */}
        <div className={styles.links}>
          {navLinks.map((link) => (
            <Link
              key={link.href}
              href={link.href}
              className={`${styles.link} ${isActive(link.href) ? styles.linkActive : ''}`}
            >
              {link.label}
            </Link>
          ))}
        </div>

        {/* Actions */}
        <div className={styles.actions}>
          <Link href="/cart" className={styles.cartLink}>
            <svg width="20" height="20" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" viewBox="0 0 24 24">
              <circle cx="9" cy="21" r="1"></circle>
              <circle cx="20" cy="21" r="1"></circle>
              <path d="M1 1h4l2.68 13.39a2 2 0 0 0 2 1.61h9.72a2 2 0 0 0 2-1.61L23 6H6"></path>
            </svg>
            <span>Cart</span>
            <span className={styles.cartBadge}>0</span>
          </Link>
          {loading ? null : user ? (
            <div style={{ position: 'relative' }} ref={dropdownRef}>
              <div className={styles.avatar} onClick={() => setDropdownOpen(!dropdownOpen)}>
                {initial}
              </div>
              {dropdownOpen && (
                <div className={styles.dropdown}>
                  <div style={{ padding: '8px 12px' }}>
                    <div style={{ fontWeight: 600, fontSize: 14 }}>{profile?.name || 'User'}</div>
                    <div style={{ fontSize: 12, color: 'var(--text-hint)', marginTop: 2 }}>
                      {user.email}
                    </div>
                    {profile?.is_premium && (
                      <div className={styles.premiumBadge} style={{ marginTop: 6 }}>
                        ★ Premium
                      </div>
                    )}
                  </div>
                  <div className={styles.dropdownDivider} />
                  <Link href="/dashboard" className={styles.dropdownItem} onClick={() => setDropdownOpen(false)}>
                    📊 Dashboard
                  </Link>
                  <Link href="/dashboard/profile" className={styles.dropdownItem} onClick={() => setDropdownOpen(false)}>
                    👤 Profile
                  </Link>
                  <Link href="/dashboard/purchases" className={styles.dropdownItem} onClick={() => setDropdownOpen(false)}>
                    🧾 Purchases
                  </Link>
                  <div className={styles.dropdownDivider} />
                  <button className={`${styles.dropdownItem} ${styles.dropdownLogout}`} onClick={handleSignOut}>
                    🚪 Sign Out
                  </button>
                </div>
              )}
            </div>
          ) : (
            <Link href="/login" className={styles.loginBtn}>
              Login / Sign up
            </Link>
          )}

          {/* Mobile hamburger */}
          <button className={styles.mobileToggle} onClick={() => setMobileOpen(!mobileOpen)} aria-label="Toggle menu">
            {mobileOpen ? '✕' : '☰'}
          </button>
        </div>
      </div>

      {/* Mobile menu */}
      <div className={`${styles.mobileMenu} ${mobileOpen ? styles.open : ''}`}>
        {navLinks.map((link) => (
          <Link
            key={link.href}
            href={link.href}
            className={`${styles.link} ${isActive(link.href) ? styles.linkActive : ''}`}
            onClick={() => setMobileOpen(false)}
          >
            {link.label}
          </Link>
        ))}
        {!user && (
          <>
            <hr className="divider" style={{ margin: '8px 0' }} />
            <Link href="/login" className={styles.loginBtn} onClick={() => setMobileOpen(false)}>
              Login / Sign up
            </Link>
          </>
        )}
      </div>
    </nav>
  )
}
