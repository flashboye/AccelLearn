// app/dashboard/page.tsx — Dashboard Home
'use client'
import { useAuth } from '@/lib/auth-context'
import Link from 'next/link'
import styles from './dashboard.module.css'

export default function DashboardPage() {
  const { profile, loading } = useAuth()

  if (loading) {
    return (
      <div style={{ padding: 40 }}>
        <div className="skeleton" style={{ width: 200, height: 32, marginBottom: 12 }} />
        <div className="skeleton" style={{ width: 300, height: 18, marginBottom: 32 }} />
        <div className={styles.statsRow}>
          {[1, 2, 3, 4].map((i) => (
            <div key={i} className="skeleton" style={{ height: 90, borderRadius: 'var(--radius-lg)' }} />
          ))}
        </div>
      </div>
    )
  }

  const isPremium = profile?.is_premium
  const premiumExpiry = profile?.premium_expires_at
    ? new Date(profile.premium_expires_at).toLocaleDateString('en-NG', {
        day: 'numeric', month: 'short', year: 'numeric',
      })
    : null

  return (
    <div>
      {/* Welcome */}
      <div className={styles.welcome}>
        <h1 className={styles.welcomeName}>
          Welcome, {profile?.name?.split(' ')[0] || 'there'} 👋
        </h1>
        <p className={styles.welcomeSubtext}>
          {profile?.university || 'AccelLearn User'} • {profile?.department || 'No department set'}
        </p>
      </div>

      {/* Premium Banner */}
      {isPremium ? (
        <div className={`${styles.premiumBanner} ${styles.premiumActiveBanner}`}>
          <div className={styles.premiumBannerText}>
            <h3>★ Premium Active</h3>
            <p>Your premium subscription is active{premiumExpiry ? ` until ${premiumExpiry}` : ''}.</p>
          </div>
        </div>
      ) : (
        <div className={styles.premiumBanner}>
          <div className={styles.premiumBannerText}>
            <h3>Unlock Premium ✨</h3>
            <p>Get model answers, explanations, quiz mode, and an ad-free experience.</p>
          </div>
          <Link href="/premium" className="btn btn-gold">
            Subscribe
          </Link>
        </div>
      )}

      {/* Quick Links */}
      <h3 style={{ marginBottom: 16, fontWeight: 700, fontSize: 16 }}>Quick Access</h3>
      <div className={styles.quickLinks}>
        <Link href="/premium" className={styles.quickLink}>
          <div className={styles.quickLinkIcon}>✨</div>
          <div className={styles.quickLinkLabel}>Premium</div>
        </Link>
        <Link href="/courses" className={styles.quickLink}>
          <div className={styles.quickLinkIcon}>📚</div>
          <div className={styles.quickLinkLabel}>Courses</div>
        </Link>
        <Link href="/projects" className={styles.quickLink}>
          <div className={styles.quickLinkIcon}>🔬</div>
          <div className={styles.quickLinkLabel}>Projects</div>
        </Link>
      </div>
    </div>
  )
}
