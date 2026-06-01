// app/courses/page.tsx
'use client'
import { useEffect, useState } from 'react'
import Link from 'next/link'
import { useAuth } from '@/lib/auth-context'
import { useToast } from '@/lib/toast-context'
import { createClient } from '@/lib/supabase/client'
import styles from '../marketplace.module.css'
import { Database } from '@/lib/database.types'

type Course = Database['public']['Tables']['courses']['Row']

declare global {
  interface Window {
    PaystackPop: {
      setup: (config: Record<string, unknown>) => { openIframe: () => void }
    }
  }
}

export default function CoursesPage() {
  const { user, profile, loading: authLoading } = useAuth()
  const toast = useToast()
  const supabase = createClient()
  const [courses, setCourses] = useState<Course[]>([])
  const [loading, setLoading] = useState(true)
  const [filter, setFilter] = useState<'all' | 'free' | 'paid'>('all')
  const [search, setSearch] = useState('')
  const [purchasing, setPurchasing] = useState<string | null>(null)

  useEffect(() => {
    fetchCourses()
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [user])

  const fetchCourses = async () => {
    setLoading(true)
    try {
      let query = supabase.from('courses').select('*')

      // Filter by user's university if logged in
      if (profile?.university) {
        query = query.eq('university', profile.university)
      }

      const { data } = await query.order('created_at', { ascending: false })
      setCourses(data || [])
    } catch (err) {
      console.error('Fetch courses error:', err)
    } finally {
      setLoading(false)
    }
  }

  const filteredCourses = courses.filter((c) => {
    if (filter === 'free' && !c.is_free) return false
    if (filter === 'paid' && c.is_free) return false
    if (search.trim()) {
      const q = search.toLowerCase()
      return c.title?.toLowerCase().includes(q) || c.course_title?.toLowerCase().includes(q) || c.course_code.toLowerCase().includes(q)
    }
    return true
  })

  const handleAccess = (course: Course) => {
    if (course.is_free && course.file_url) {
      window.open(course.file_url, '_blank')
    }
  }

  const handlePurchase = async (course: Course) => {
    if (!user) return
    setPurchasing(course.id)

    try {
      // Initialize course checkout via edge function
      const { data, error } = await supabase.functions.invoke('paystack_checkout_url', {
        body: {
          item_type: 'course',
          item_id: course.id,
          amount: course.price,
          email: user.email,
        },
      })

      if (error || !data?.authorization_url) {
        toast.error('Failed to start checkout. Please try again.')
        setPurchasing(null)
        return
      }

      // Use Paystack inline if available, otherwise redirect
      if (window.PaystackPop && data.reference) {
        const handler = window.PaystackPop.setup({
          key: process.env.NEXT_PUBLIC_PAYSTACK_PUBLIC_KEY,
          email: user.email,
          amount: (course.price || 0) * 100,
          currency: 'NGN',
          ref: data.reference,
          callback: async () => {
            // Verify and access
            toast.success('🎉 Course purchased! You can now access it.')
            setPurchasing(null)
          },
          onClose: () => setPurchasing(null),
        })
        handler.openIframe()
      } else {
        window.location.href = data.authorization_url
      }
    } catch {
      toast.error('Payment failed. Please try again.')
      setPurchasing(null)
    }
  }

  if (!user && !authLoading) {
    return (
      <div className={styles.page}>
        <div className={styles.inner}>
          <div className={styles.loginPrompt}>
            <h2>📚 Courses</h2>
            <p>Log in to browse courses available for your university and department.</p>
            <Link href="/login?redirect=/courses" className="btn btn-primary">
              Log In to Continue
            </Link>
          </div>
        </div>
      </div>
    )
  }

  return (
    <div className={styles.page}>
      <div className={styles.inner}>
        <div className={styles.header}>
          <h1>📚 Courses</h1>
          <div className={styles.filters}>
            {(['all', 'free', 'paid'] as const).map((f) => (
              <button
                key={f}
                className={`${styles.filterChip} ${filter === f ? styles.filterChipActive : ''}`}
                onClick={() => setFilter(f)}
              >
                {f === 'all' ? 'All' : f === 'free' ? 'Free' : 'Paid'}
              </button>
            ))}
          </div>
        </div>

        <div style={{ marginBottom: 24 }}>
          <input
            className={`input ${styles.search}`}
            placeholder="Search by title or course code..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>

        {loading ? (
          <div className={styles.grid}>
            {[1, 2, 3, 4, 5, 6].map((i) => (
              <div key={i} className="skeleton" style={{ height: 220, borderRadius: 'var(--radius-xl)' }} />
            ))}
          </div>
        ) : filteredCourses.length === 0 ? (
          <div className={styles.emptyState}>
            <div className={styles.emptyIcon}>📚</div>
            <p>No courses found.</p>
          </div>
        ) : (
          <div className={styles.grid}>
            {filteredCourses.map((course) => (
              <div key={course.id} className={styles.card}>
                <div className={styles.cardHeader}>
                  <div className={styles.cardIcon}>📚</div>
                  <span className={`badge ${course.is_free ? 'badge-free' : 'badge-paid'}`}>
                    {course.is_free ? 'Free' : `₦${course.price?.toLocaleString()}`}
                  </span>
                </div>
                <div className={styles.cardTitle}>{course.title || course.course_title}</div>
                <div className={styles.cardMeta}>
                  {course.course_code} • {course.lecturer_name || 'Unknown Lecturer'}
                </div>
                <div className={styles.cardFooter}>
                  {course.is_free ? (
                    <>
                      <span className={styles.cardPrice} style={{ color: '#16a34a' }}>Free</span>
                      <button className="btn btn-primary btn-sm" onClick={() => handleAccess(course)}>
                        Download
                      </button>
                    </>
                  ) : (
                    <>
                      <span className={styles.cardPrice}>₦{course.price?.toLocaleString()}</span>
                      <button
                        className="btn btn-primary btn-sm"
                        onClick={() => handlePurchase(course)}
                        disabled={purchasing === course.id}
                      >
                        {purchasing === course.id ? (
                          <span className="spinner" />
                        ) : (
                          'Purchase'
                        )}
                      </button>
                    </>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}
