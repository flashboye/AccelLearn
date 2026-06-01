// app/(auth)/signup/page.tsx
'use client'
import { useState, useEffect } from 'react'
import Link from 'next/link'
import Image from 'next/image'
import { createClient } from '@/lib/supabase/client'
import styles from '../auth.module.css'

export default function SignUpPage() {
  const [name, setName] = useState('')
  const [university, setUniversity] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [role, setRole] = useState('student')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)
  const [verified, setVerified] = useState(false)

  const [universities, setUniversities] = useState<{ name: string; abbreviation: string | null }[]>([])
  const [uniQuery, setUniQuery] = useState('')
  const [showUniDropdown, setShowUniDropdown] = useState(false)

  const supabase = createClient()

  useEffect(() => {
    supabase
      .from('universities')
      .select('name, abbreviation')
      .then(({ data }) => {
        if (data) setUniversities(data)
      })
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const filteredUnis = uniQuery.trim()
    ? universities.filter((u) => u.name.toLowerCase().includes(uniQuery.toLowerCase()))
    : []

  const handleSignUp = async (e: React.FormEvent) => {
    e.preventDefault()
    setError('')

    if (!name.trim() || !university.trim() || !email.trim() || !password.trim()) {
      setError('Please fill in all fields.')
      return
    }

    const uniRecord = universities.find(
      (u) => u.name.toLowerCase() === university.toLowerCase()
    )
    if (universities.length > 0 && !uniRecord) {
      setError('Please select a valid university from the suggestions.')
      return
    }

    setLoading(true)
    try {
      const { data, error: authError } = await supabase.auth.signUp({
        email: email.trim(),
        password: password.trim(),
        options: {
          data: {
            name: name.trim(),
            university: university.trim(),
            university_abbr: uniRecord?.abbreviation || '',
            role,
          },
          emailRedirectTo: `${window.location.origin}/login`,
        },
      })

      if (authError) {
        const msg = authError.message.toLowerCase()
        if (msg.includes('already') && msg.includes('registered')) {
          setError('This email is already registered.')
        } else if (msg.includes('password')) {
          setError('Password is too weak. Use at least 6 characters.')
        } else {
          setError(authError.message)
        }
        return
      }

      // If session is null → email confirmation required
      if (!data.session) {
        setVerified(true)
        return
      }
    } catch {
      setError('Something went wrong. Please try again.')
    } finally {
      setLoading(false)
    }
  }

  if (verified) {
    return (
      <div className={styles.page}>
        <div className={styles.card}>
          <div className={styles.verifyBox}>
            <div className={styles.verifyIcon}>📧</div>
            <h2 className={styles.title} style={{ textAlign: 'center' }}>Verify your email</h2>
            <p className={styles.subtitle} style={{ textAlign: 'center' }}>
              We sent a verification link to
            </p>
            <div className={styles.verifyEmail}>{email}</div>
            <p style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 16, lineHeight: 1.6 }}>
              Please check your inbox and click the link to activate your AccelLearn account. Check spam if you can&apos;t find it.
            </p>
            <div style={{ marginTop: 32 }}>
              <Link href="/login" className="btn btn-secondary btn-full">
                Back to Login
              </Link>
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

        <h1 className={styles.title}>Create account</h1>
        <p className={styles.subtitle}>Join AccelLearn today</p>

        {error && <div className={styles.error}>{error}</div>}

        <form className={styles.form} onSubmit={handleSignUp}>
          <div className="input-group">
            <label htmlFor="name">Full Name</label>
            <input
              id="name"
              type="text"
              className="input"
              placeholder="John Doe"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
            />
          </div>

          <div className="input-group" style={{ position: 'relative' }}>
            <label htmlFor="university">University</label>
            <input
              id="university"
              type="text"
              className="input"
              placeholder="Start typing your university..."
              value={uniQuery || university}
              onChange={(e) => {
                setUniQuery(e.target.value)
                setUniversity(e.target.value)
                setShowUniDropdown(true)
              }}
              onFocus={() => setShowUniDropdown(true)}
              onBlur={() => setTimeout(() => setShowUniDropdown(false), 200)}
              required
            />
            {showUniDropdown && filteredUnis.length > 0 && (
              <div className={styles.uniDropdown}>
                {filteredUnis.map((u) => (
                  <div
                    key={u.name}
                    className={styles.uniOption}
                    onMouseDown={() => {
                      setUniversity(u.name)
                      setUniQuery(u.name)
                      setShowUniDropdown(false)
                    }}
                  >
                    {u.name}
                  </div>
                ))}
              </div>
            )}
          </div>

          <div className="input-group">
            <label htmlFor="signup-email">Email</label>
            <input
              id="signup-email"
              type="email"
              className="input"
              placeholder="you@example.com"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
            />
          </div>

          <div className="input-group">
            <label htmlFor="signup-password">Password</label>
            <div style={{ position: 'relative' }}>
              <input
                id="signup-password"
                type={showPassword ? 'text' : 'password'}
                className="input"
                style={{ width: '100%', paddingRight: 48 }}
                placeholder="Min 6 characters"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
                minLength={6}
              />
              <button
                type="button"
                onClick={() => setShowPassword(!showPassword)}
                style={{
                  position: 'absolute', right: 12, top: '50%', transform: 'translateY(-50%)',
                  background: 'none', border: 'none', cursor: 'pointer', color: 'var(--text-hint)', fontSize: 16,
                }}
              >
                {showPassword ? '🙈' : '👁️'}
              </button>
            </div>
          </div>

          <div className="input-group">
            <label>I am a...</label>
            <div className={styles.roleSelect}>
              <button
                type="button"
                className={`${styles.roleChip} ${role === 'student' ? styles.roleChipActive : ''}`}
                onClick={() => setRole('student')}
              >
                <div className={styles.roleIcon}>🎓</div>
                <div className={styles.roleLabel}>Student</div>
              </button>
              <button
                type="button"
                className={`${styles.roleChip} ${role === 'staff' ? styles.roleChipActive : ''}`}
                onClick={() => setRole('staff')}
              >
                <div className={styles.roleIcon}>💼</div>
                <div className={styles.roleLabel}>Staff</div>
              </button>
            </div>
          </div>

          <button type="submit" className="btn btn-primary btn-full" disabled={loading}>
            {loading ? <span className="spinner" /> : 'Create Account'}
          </button>
        </form>

        <div style={{ marginTop: 20 }} className={styles.linkRow}>
          Already have an account?{' '}
          <Link href="/login">Login</Link>
        </div>
      </div>
    </div>
  )
}
