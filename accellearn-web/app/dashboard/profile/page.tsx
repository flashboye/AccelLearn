// app/dashboard/profile/page.tsx
'use client'
import { useAuth } from '@/lib/auth-context'
import styles from '../dashboard.module.css'

export default function ProfilePage() {
  const { profile, user, loading } = useAuth()

  if (loading) {
    return (
      <div>
        <h2 style={{ fontWeight: 700, marginBottom: 24 }}>Profile</h2>
        {[1, 2, 3, 4, 5].map((i) => (
          <div key={i} className="skeleton" style={{ height: 50, marginBottom: 16, borderRadius: 'var(--radius-sm)' }} />
        ))}
      </div>
    )
  }

  const fields = [
    { label: 'Name', value: profile?.name },
    { label: 'Email', value: user?.email },
    { label: 'Role', value: profile?.role?.toUpperCase() },
    { label: 'University', value: profile?.university },
    { label: 'Department', value: profile?.department || 'Not set' },
    { label: 'Premium Status', value: profile?.is_premium ? '✅ Active' : '❌ Inactive' },
    ...(profile?.premium_expires_at
      ? [{
          label: 'Premium Expires',
          value: new Date(profile.premium_expires_at).toLocaleDateString('en-NG', {
            day: 'numeric', month: 'long', year: 'numeric',
          }),
        }]
      : []),
  ]

  return (
    <div>
      <h2 style={{ fontWeight: 700, marginBottom: 24 }}>Profile</h2>
      <div className={`card-static ${styles.profileGrid}`}>
        {fields.map((f) => (
          <div key={f.label} className={styles.profileField}>
            <span className={styles.profileLabel}>{f.label}</span>
            <span className={styles.profileValue}>{f.value || '—'}</span>
          </div>
        ))}
      </div>
    </div>
  )
}
