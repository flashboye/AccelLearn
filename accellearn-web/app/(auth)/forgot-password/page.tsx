// app/(auth)/forgot-password/page.tsx
'use client'
import { useState } from 'react'
import Link from 'next/link'
import Image from 'next/image'
import { createClient } from '@/lib/supabase/client'
import styles from '../auth.module.css'

export default function ForgotPasswordPage() {
  const [email, setEmail] = useState('')
  const [loading, setLoading] = useState(false)
  const [sent, setSent] = useState(false)
  const [error, setError] = useState('')

  const handleReset = async (e: React.FormEvent) => {
    e.preventDefault()
    setError('')
    setLoading(true)

    try {
      const supabase = createClient()
      const { error: resetError } = await supabase.auth.resetPasswordForEmail(email.trim(), {
        redirectTo: `${window.location.origin}/update-password`,
      })

      if (resetError) {
        setError(resetError.message)
        return
      }
      setSent(true)
    } catch {
      setError('Something went wrong. Please try again.')
    } finally {
      setLoading(false)
    }
  }

  if (sent) {
    return (
      <div className={styles.page}>
        <div className={styles.card}>
          <div className={styles.verifyBox}>
            <div className={styles.verifyIcon}>📧</div>
            <h2 className={styles.title} style={{ textAlign: 'center' }}>Check your email</h2>
            <p style={{ fontSize: 14, color: 'var(--text-secondary)', marginTop: 12, lineHeight: 1.6, textAlign: 'center' }}>
              We sent a password reset link to <strong>{email}</strong>. Click the link to set a new password.
            </p>
            <div style={{ marginTop: 32 }}>
              <Link href="/login" className="btn btn-secondary btn-full">Back to Login</Link>
            </div>
          </div>
        </div>
      </div>
    )
  }

  return (
    <div className={styles.page}>
      <div className={styles.card}>
        <Link href="/" className={styles.logo}>
          <Image src="/logo.png" alt="AccelLearn" width={44} height={44} className={styles.logoImg} />
          AccelLearn
        </Link>
        <div className={styles.tagline}>Your past questions, structured.</div>

        <h1 className={styles.title}>Reset password</h1>
        <p className={styles.subtitle}>Enter your email and we&apos;ll send you a reset link.</p>

        {error && <div className={styles.error}>{error}</div>}

        <form className={styles.form} onSubmit={handleReset}>
          <div className="input-group">
            <label htmlFor="reset-email">Email</label>
            <input
              id="reset-email"
              type="email"
              className="input"
              placeholder="you@example.com"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
            />
          </div>

          <button type="submit" className="btn btn-primary btn-full" disabled={loading}>
            {loading ? <span className="spinner" /> : 'Send Reset Link'}
          </button>
        </form>

        <div style={{ marginTop: 20 }} className={styles.linkRow}>
          Remember your password?{' '}
          <Link href="/login">Login</Link>
        </div>
      </div>
    </div>
  )
}
