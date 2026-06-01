// app/projects/page.tsx
'use client'
import { useEffect, useState } from 'react'
import Link from 'next/link'
import { useAuth } from '@/lib/auth-context'
import { useToast } from '@/lib/toast-context'
import { createClient } from '@/lib/supabase/client'
import styles from '../marketplace.module.css'
import { Database } from '@/lib/database.types'

type ProjectMaterial = Database['public']['Tables']['project_materials']['Row']

declare global {
  interface Window {
    PaystackPop: {
      setup: (config: Record<string, unknown>) => { openIframe: () => void }
    }
  }
}

export default function ProjectsPage() {
  const { user, loading: authLoading } = useAuth()
  const toast = useToast()
  const supabase = createClient()
  const [projects, setProjects] = useState<ProjectMaterial[]>([])
  const [purchasedIds, setPurchasedIds] = useState<Set<string>>(new Set())
  const [loading, setLoading] = useState(true)
  const [filter, setFilter] = useState<'all' | 'free' | 'paid'>('all')
  const [search, setSearch] = useState('')
  const [purchasing, setPurchasing] = useState<string | null>(null)

  useEffect(() => {
    fetchProjects()
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [user])

  const fetchProjects = async () => {
    setLoading(true)
    try {
      const { data } = await supabase
        .from('project_materials')
        .select('*')
        .order('created_at', { ascending: false })
      setProjects(data || [])

      // Fetch user's purchased projects
      if (user) {
        const { data: purchases } = await supabase
          .from('project_purchases')
          .select('project_id')
          .eq('user_id', user.id)
        if (purchases) {
          setPurchasedIds(new Set(purchases.map((p) => p.project_id)))
        }
      }
    } catch (err) {
      console.error('Fetch projects error:', err)
    } finally {
      setLoading(false)
    }
  }

  const filteredProjects = projects.filter((p) => {
    if (filter === 'free' && !p.is_free) return false
    if (filter === 'paid' && p.is_free) return false
    if (search.trim()) {
      const q = search.toLowerCase()
      return p.title.toLowerCase().includes(q) || p.description?.toLowerCase().includes(q)
    }
    return true
  })

  const handleAccess = async (project: ProjectMaterial) => {
    if (project.is_free) {
      if (project.file_url) {
        window.open(project.file_url, '_blank')
      } else {
        toast.info('No file available for this project yet.')
      }
      return
    }

    // Get signed URL for purchased project
    try {
      const { data } = await supabase.functions.invoke('project_signed_url', {
        body: { project_id: project.id },
      })
      if (data?.url) {
        window.open(data.url, '_blank')
      } else {
        toast.error('Failed to get download link. Please try again.')
      }
    } catch {
      toast.error('Failed to access file. Please try again.')
    }
  }

  const handlePurchase = async (project: ProjectMaterial) => {
    if (!user) return
    setPurchasing(project.id)

    try {
      const { data, error } = await supabase.functions.invoke('paystack_checkout_url', {
        body: {
          item_type: 'project',
          item_id: project.id,
          amount: project.price,
          email: user.email,
        },
      })

      if (error || !data?.authorization_url) {
        toast.error('Failed to start checkout. Please try again.')
        setPurchasing(null)
        return
      }

      if (window.PaystackPop && data.reference) {
        const handler = window.PaystackPop.setup({
          key: process.env.NEXT_PUBLIC_PAYSTACK_PUBLIC_KEY,
          email: user.email,
          amount: (project.price || 0) * 100,
          currency: 'NGN',
          ref: data.reference,
          callback: async (response: { reference: string }) => {
            // Verify payment
            try {
              const { data: verifyData } = await supabase.functions.invoke('paystack_verify', {
                body: { reference: response.reference },
              })
              if (verifyData?.paid) {
                setPurchasedIds((prev) => new Set(prev).add(project.id))
                toast.success('🎉 Project purchased! You can now access it.')
              }
            } catch {
              toast.warning('Payment verification pending. It may take a moment to unlock.')
            }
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
            <h2>🔬 Project Materials</h2>
            <p>Log in to browse project templates, samples, and guides.</p>
            <Link href="/login?redirect=/projects" className="btn btn-primary">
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
          <h1>🔬 Project Materials</h1>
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
            placeholder="Search projects..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>

        {loading ? (
          <div className={styles.grid}>
            {[1, 2, 3, 4].map((i) => (
              <div key={i} className="skeleton" style={{ height: 220, borderRadius: 'var(--radius-xl)' }} />
            ))}
          </div>
        ) : filteredProjects.length === 0 ? (
          <div className={styles.emptyState}>
            <div className={styles.emptyIcon}>🔬</div>
            <p>No projects found.</p>
          </div>
        ) : (
          <div className={styles.grid}>
            {filteredProjects.map((project) => {
              const isPurchased = purchasedIds.has(project.id)
              const canAccess = project.is_free || isPurchased

              return (
                <div key={project.id} className={styles.card}>
                  <div className={styles.cardHeader}>
                    <div className={styles.cardIcon}>🔬</div>
                    <span className={`badge ${project.is_free ? 'badge-free' : isPurchased ? 'badge-active' : 'badge-paid'}`}>
                      {project.is_free ? 'Free' : isPurchased ? 'Purchased' : `₦${project.price?.toLocaleString()}`}
                    </span>
                  </div>
                  <div className={styles.cardTitle}>{project.title}</div>
                  {project.department && (
                    <div className={styles.cardMeta}>{project.department}</div>
                  )}
                  {project.description && (
                    <div className={styles.cardDesc}>{project.description}</div>
                  )}
                  <div className={styles.cardFooter}>
                    {canAccess ? (
                      <>
                        <span className={styles.cardPrice} style={{ color: '#16a34a' }}>
                          {project.is_free ? 'Free' : '✅ Owned'}
                        </span>
                        <button className="btn btn-primary btn-sm" onClick={() => handleAccess(project)}>
                          Access
                        </button>
                      </>
                    ) : (
                      <>
                        <span className={styles.cardPrice}>₦{project.price?.toLocaleString()}</span>
                        <button
                          className="btn btn-primary btn-sm"
                          onClick={() => handlePurchase(project)}
                          disabled={purchasing === project.id}
                        >
                          {purchasing === project.id ? (
                            <span className="spinner" />
                          ) : (
                            'Purchase'
                          )}
                        </button>
                      </>
                    )}
                  </div>
                </div>
              )
            })}
          </div>
        )}
      </div>
    </div>
  )
}
