// app/dashboard/purchases/page.tsx
'use client'
import { useEffect, useState } from 'react'
import { useAuth } from '@/lib/auth-context'
import { createClient } from '@/lib/supabase/client'
import styles from '../dashboard.module.css'
import { Database } from '@/lib/database.types'

type ProjectPurchase = Database['public']['Tables']['project_purchases']['Row']

interface Purchase {
  id: string
  item_type: string
  item_name: string
  amount: number
  created_at: string
  status: string
}

export default function PurchasesPage() {
  const { user } = useAuth()
  const [purchases, setPurchases] = useState<Purchase[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    if (!user) return
    const supabase = createClient()

    // Fetch project purchases
    supabase
      .from('project_purchases')
      .select('id, project_id, amount, created_at')
      .eq('user_id', user.id)
      .order('created_at', { ascending: false })
      .then(({ data }) => {
        const items: Purchase[] = (data as unknown as ProjectPurchase[] || []).map((p) => ({
          id: String(p.id),
          item_type: 'Project',
          item_name: `Project #${p.project_id}`,
          amount: Number(p.amount || 0),
          created_at: String(p.created_at),
          status: 'Paid',
        }))
        setPurchases(items)
        setLoading(false)
      })
  }, [user])

  if (loading) {
    return (
      <div>
        <h2 style={{ fontWeight: 700, marginBottom: 24 }}>Purchase History</h2>
        {[1, 2, 3].map((i) => (
          <div key={i} className="skeleton" style={{ height: 48, marginBottom: 8, borderRadius: 'var(--radius-sm)' }} />
        ))}
      </div>
    )
  }

  return (
    <div>
      <h2 style={{ fontWeight: 700, marginBottom: 24 }}>Purchase History</h2>

      {purchases.length === 0 ? (
        <div className={styles.emptyState}>
          <div className={styles.emptyIcon}>🧾</div>
          <p>No purchases yet. Browse our courses and projects!</p>
        </div>
      ) : (
        <div className="card-static" style={{ padding: 0, overflow: 'hidden' }}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th>Item</th>
                <th>Type</th>
                <th>Amount</th>
                <th>Date</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {purchases.map((p) => (
                <tr key={p.id}>
                  <td style={{ fontWeight: 500, color: 'var(--text-primary)' }}>{p.item_name}</td>
                  <td>{p.item_type}</td>
                  <td>₦{p.amount.toLocaleString()}</td>
                  <td>
                    {new Date(p.created_at).toLocaleDateString('en-NG', {
                      day: 'numeric', month: 'short', year: 'numeric',
                    })}
                  </td>
                  <td>
                    <span className="badge badge-active">{p.status}</span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
