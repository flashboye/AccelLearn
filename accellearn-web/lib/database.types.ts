export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "13.0.5"
  }
  public: {
    Tables: {
      admin_users: {
        Row: {
          created_at: string | null
          department: string | null
          email: string | null
          id: string
          is_active: boolean | null
          role: string
          university: string | null
          user_id: string | null
        }
        Insert: {
          created_at?: string | null
          department?: string | null
          email?: string | null
          id?: string
          is_active?: boolean | null
          role: string
          university?: string | null
          user_id?: string | null
        }
        Update: {
          created_at?: string | null
          department?: string | null
          email?: string | null
          id?: string
          is_active?: boolean | null
          role?: string
          university?: string | null
          user_id?: string | null
        }
        Relationships: []
      }
      answers: {
        Row: {
          answer_url: string
          approved: boolean | null
          approved_at: string | null
          approved_by: string | null
          created_at: string | null
          created_by: string | null
          department: string | null
          id: string
          question_id: string | null
          recommended: boolean | null
          recommended_at: string | null
          recommended_by: string | null
          university: string
          uploaded_by: string | null
        }
        Insert: {
          answer_url: string
          approved?: boolean | null
          approved_at?: string | null
          approved_by?: string | null
          created_at?: string | null
          created_by?: string | null
          department?: string | null
          id?: string
          question_id?: string | null
          recommended?: boolean | null
          recommended_at?: string | null
          recommended_by?: string | null
          university: string
          uploaded_by?: string | null
        }
        Update: {
          answer_url?: string
          approved?: boolean | null
          approved_at?: string | null
          approved_by?: string | null
          created_at?: string | null
          created_by?: string | null
          department?: string | null
          id?: string
          question_id?: string | null
          recommended?: boolean | null
          recommended_at?: string | null
          recommended_by?: string | null
          university?: string
          uploaded_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "answers_approved_by_fkey"
            columns: ["approved_by"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "answers_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "answers_question_id_fkey"
            columns: ["question_id"]
            isOneToOne: false
            referencedRelation: "questions"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "answers_recommended_by_fkey"
            columns: ["recommended_by"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
        ]
      }
      app_settings: {
        Row: {
          created_at: string | null
          description: string | null
          id: string
          setting_key: string
          setting_value: string
        }
        Insert: {
          created_at?: string | null
          description?: string | null
          id?: string
          setting_key: string
          setting_value: string
        }
        Update: {
          created_at?: string | null
          description?: string | null
          id?: string
          setting_key?: string
          setting_value?: string
        }
        Relationships: []
      }
      broadcast_notifications: {
        Row: {
          admin_id: string | null
          body: string
          created_at: string | null
          id: string
          sent_count: number | null
          target_type: string
          target_value: string | null
          title: string
        }
        Insert: {
          admin_id?: string | null
          body: string
          created_at?: string | null
          id?: string
          sent_count?: number | null
          target_type: string
          target_value?: string | null
          title: string
        }
        Update: {
          admin_id?: string | null
          body?: string
          created_at?: string | null
          id?: string
          sent_count?: number | null
          target_type?: string
          target_value?: string | null
          title?: string
        }
        Relationships: []
      }
      course_purchases: {
        Row: {
          amount: number | null
          course_id: string
          created_at: string
          currency: string
          id: string
          status: string
          user_id: string
        }
        Insert: {
          amount?: number | null
          course_id: string
          created_at?: string
          currency?: string
          id?: string
          status?: string
          user_id: string
        }
        Update: {
          amount?: number | null
          course_id?: string
          created_at?: string
          currency?: string
          id?: string
          status?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "course_purchases_course_id_fkey"
            columns: ["course_id"]
            isOneToOne: false
            referencedRelation: "courses"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "course_purchases_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      courses: {
        Row: {
          course_code: string
          course_title: string | null
          created_at: string | null
          created_by: string | null
          currency: string
          department: string
          file_name: string | null
          file_path: string | null
          file_url: string | null
          id: string
          is_active: boolean
          is_free: boolean
          lecturer_name: string | null
          level: string | null
          price: number | null
          title: string
          university: string
        }
        Insert: {
          course_code: string
          course_title?: string | null
          created_at?: string | null
          created_by?: string | null
          currency?: string
          department: string
          file_name?: string | null
          file_path?: string | null
          file_url?: string | null
          id?: string
          is_active?: boolean
          is_free?: boolean
          lecturer_name?: string | null
          level?: string | null
          price?: number | null
          title: string
          university: string
        }
        Update: {
          course_code?: string
          course_title?: string | null
          created_at?: string | null
          created_by?: string | null
          currency?: string
          department?: string
          file_name?: string | null
          file_path?: string | null
          file_url?: string | null
          id?: string
          is_active?: boolean
          is_free?: boolean
          lecturer_name?: string | null
          level?: string | null
          price?: number | null
          title?: string
          university?: string
        }
        Relationships: []
      }
      moderator_invites: {
        Row: {
          created_at: string | null
          created_by: string | null
          department: string | null
          email: string
          expires_at: string
          id: string
          role: string | null
          token: string
          university: string
          used: boolean
          used_at: string | null
          used_by: string | null
        }
        Insert: {
          created_at?: string | null
          created_by?: string | null
          department?: string | null
          email: string
          expires_at: string
          id?: string
          role?: string | null
          token: string
          university: string
          used?: boolean
          used_at?: string | null
          used_by?: string | null
        }
        Update: {
          created_at?: string | null
          created_by?: string | null
          department?: string | null
          email?: string
          expires_at?: string
          id?: string
          role?: string | null
          token?: string
          university?: string
          used?: boolean
          used_at?: string | null
          used_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "moderator_invites_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
        ]
      }
      notifications: {
        Row: {
          body: string
          created_at: string | null
          id: string
          is_read: boolean | null
          target_type: string | null
          target_value: string | null
          title: string
          type: string
          user_id: string | null
        }
        Insert: {
          body: string
          created_at?: string | null
          id?: string
          is_read?: boolean | null
          target_type?: string | null
          target_value?: string | null
          title: string
          type: string
          user_id?: string | null
        }
        Update: {
          body?: string
          created_at?: string | null
          id?: string
          is_read?: boolean | null
          target_type?: string | null
          target_value?: string | null
          title?: string
          type?: string
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "notifications_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      premium_subscriptions: {
        Row: {
          amount: number
          amount_kobo: number
          created_at: string | null
          currency: string | null
          expires_at: string | null
          id: string
          paid_at: string | null
          reference: string
          status: string | null
          user_id: string
        }
        Insert: {
          amount: number
          amount_kobo: number
          created_at?: string | null
          currency?: string | null
          expires_at?: string | null
          id?: string
          paid_at?: string | null
          reference: string
          status?: string | null
          user_id: string
        }
        Update: {
          amount?: number
          amount_kobo?: number
          created_at?: string | null
          currency?: string | null
          expires_at?: string | null
          id?: string
          paid_at?: string | null
          reference?: string
          status?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "premium_subscriptions_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      project_materials: {
        Row: {
          created_at: string
          created_by: string | null
          currency: string
          department: string
          description: string | null
          file_name: string | null
          file_path: string | null
          file_url: string | null
          id: string
          is_active: boolean
          is_free: boolean
          price: number | null
          title: string
          university: string
          uploaded_by: string | null
        }
        Insert: {
          created_at?: string
          created_by?: string | null
          currency?: string
          department: string
          description?: string | null
          file_name?: string | null
          file_path?: string | null
          file_url?: string | null
          id?: string
          is_active?: boolean
          is_free?: boolean
          price?: number | null
          title: string
          university: string
          uploaded_by?: string | null
        }
        Update: {
          created_at?: string
          created_by?: string | null
          currency?: string
          department?: string
          description?: string | null
          file_name?: string | null
          file_path?: string | null
          file_url?: string | null
          id?: string
          is_active?: boolean
          is_free?: boolean
          price?: number | null
          title?: string
          university?: string
          uploaded_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "project_materials_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
        ]
      }
      project_purchases: {
        Row: {
          amount: number
          amount_kobo: number | null
          created_at: string
          currency: string
          id: string
          paid_at: string | null
          project_id: string
          reference: string | null
          status: string
          user_id: string
        }
        Insert: {
          amount: number
          amount_kobo?: number | null
          created_at?: string
          currency?: string
          id?: string
          paid_at?: string | null
          project_id: string
          reference?: string | null
          status?: string
          user_id: string
        }
        Update: {
          amount?: number
          amount_kobo?: number | null
          created_at?: string
          currency?: string
          id?: string
          paid_at?: string | null
          project_id?: string
          reference?: string | null
          status?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "project_purchases_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "project_materials"
            referencedColumns: ["id"]
          },
        ]
      }
      purchases: {
        Row: {
          amount: number
          created_at: string
          currency: string
          id: string
          item_id: string
          item_type: string
          provider: string
          reference: string
          status: string
          user_id: string
        }
        Insert: {
          amount: number
          created_at?: string
          currency?: string
          id?: string
          item_id: string
          item_type: string
          provider?: string
          reference: string
          status?: string
          user_id: string
        }
        Update: {
          amount?: number
          created_at?: string
          currency?: string
          id?: string
          item_id?: string
          item_type?: string
          provider?: string
          reference?: string
          status?: string
          user_id?: string
        }
        Relationships: []
      }
      qna: {
        Row: {
          answer_url: string | null
          course_code: string
          created_at: string | null
          id: string
          question_url: string
          search_key: string
          session: string
          status: string | null
          title: string
          university: string | null
          uploaded_by: string
          year: string
        }
        Insert: {
          answer_url?: string | null
          course_code: string
          created_at?: string | null
          id?: string
          question_url: string
          search_key: string
          session: string
          status?: string | null
          title: string
          university?: string | null
          uploaded_by: string
          year: string
        }
        Update: {
          answer_url?: string | null
          course_code?: string
          created_at?: string | null
          id?: string
          question_url?: string
          search_key?: string
          session?: string
          status?: string | null
          title?: string
          university?: string | null
          uploaded_by?: string
          year?: string
        }
        Relationships: []
      }
      question_assignments: {
        Row: {
          assigned_by_admin_user_id: string | null
          created_at: string
          id: string
          moderator_admin_user_id: string
          question_id: string
          status: string
        }
        Insert: {
          assigned_by_admin_user_id?: string | null
          created_at?: string
          id?: string
          moderator_admin_user_id: string
          question_id: string
          status?: string
        }
        Update: {
          assigned_by_admin_user_id?: string | null
          created_at?: string
          id?: string
          moderator_admin_user_id?: string
          question_id?: string
          status?: string
        }
        Relationships: [
          {
            foreignKeyName: "qa_admin_fk"
            columns: ["assigned_by_admin_user_id"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "qa_mod_fk"
            columns: ["moderator_admin_user_id"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "qa_question_fk"
            columns: ["question_id"]
            isOneToOne: false
            referencedRelation: "questions"
            referencedColumns: ["id"]
          },
        ]
      }
      question_items: {
        Row: {
          correct_answer: string | null
          created_at: string
          explanation: string | null
          id: string
          marks: number | null
          options: Json | null
          question_number: number
          question_set_id: string
          question_text: string
          question_type: string
        }
        Insert: {
          correct_answer?: string | null
          created_at?: string
          explanation?: string | null
          id?: string
          marks?: number | null
          options?: Json | null
          question_number: number
          question_set_id: string
          question_text: string
          question_type?: string
        }
        Update: {
          correct_answer?: string | null
          created_at?: string
          explanation?: string | null
          id?: string
          marks?: number | null
          options?: Json | null
          question_number?: number
          question_set_id?: string
          question_text?: string
          question_type?: string
        }
        Relationships: [
          {
            foreignKeyName: "question_items_question_set_fkey"
            columns: ["question_set_id"]
            isOneToOne: false
            referencedRelation: "questions"
            referencedColumns: ["id"]
          },
        ]
      }
      questions: {
        Row: {
          answer: string | null
          answer_url: string | null
          approved: boolean | null
          approved_at: string | null
          approved_by: string | null
          course: string | null
          course_code: string | null
          created_at: string | null
          department: string | null
          fingerprint: string | null
          id: string
          question: string | null
          question_url: string | null
          recommended: boolean | null
          recommended_at: string | null
          recommended_by: string | null
          rejected: boolean | null
          rejected_reason: string | null
          search_key: string | null
          semester: string | null
          session: string | null
          timestamp: string | null
          title: string | null
          university: string | null
          upload_role: string | null
          uploaded_by: string | null
          uploaderRole: string | null
          year: string | null
        }
        Insert: {
          answer?: string | null
          answer_url?: string | null
          approved?: boolean | null
          approved_at?: string | null
          approved_by?: string | null
          course?: string | null
          course_code?: string | null
          created_at?: string | null
          department?: string | null
          fingerprint?: string | null
          id?: string
          question?: string | null
          question_url?: string | null
          recommended?: boolean | null
          recommended_at?: string | null
          recommended_by?: string | null
          rejected?: boolean | null
          rejected_reason?: string | null
          search_key?: string | null
          semester?: string | null
          session?: string | null
          timestamp?: string | null
          title?: string | null
          university?: string | null
          upload_role?: string | null
          uploaded_by?: string | null
          uploaderRole?: string | null
          year?: string | null
        }
        Update: {
          answer?: string | null
          answer_url?: string | null
          approved?: boolean | null
          approved_at?: string | null
          approved_by?: string | null
          course?: string | null
          course_code?: string | null
          created_at?: string | null
          department?: string | null
          fingerprint?: string | null
          id?: string
          question?: string | null
          question_url?: string | null
          recommended?: boolean | null
          recommended_at?: string | null
          recommended_by?: string | null
          rejected?: boolean | null
          rejected_reason?: string | null
          search_key?: string | null
          semester?: string | null
          session?: string | null
          timestamp?: string | null
          title?: string | null
          university?: string | null
          upload_role?: string | null
          uploaded_by?: string | null
          uploaderRole?: string | null
          year?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "questions_approved_by_fkey"
            columns: ["approved_by"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "questions_recommended_by_fkey"
            columns: ["recommended_by"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
        ]
      }
      quiz_attempts: {
        Row: {
          answers: Json | null
          correct_answers: number | null
          course_code: string | null
          course_title: string | null
          created_at: string | null
          duration_minutes: number | null
          id: string
          question_set_id: string
          score_percent: number | null
          time_taken_seconds: number | null
          timed: boolean | null
          total_questions: number | null
          user_id: string
        }
        Insert: {
          answers?: Json | null
          correct_answers?: number | null
          course_code?: string | null
          course_title?: string | null
          created_at?: string | null
          duration_minutes?: number | null
          id?: string
          question_set_id: string
          score_percent?: number | null
          time_taken_seconds?: number | null
          timed?: boolean | null
          total_questions?: number | null
          user_id: string
        }
        Update: {
          answers?: Json | null
          correct_answers?: number | null
          course_code?: string | null
          course_title?: string | null
          created_at?: string | null
          duration_minutes?: number | null
          id?: string
          question_set_id?: string
          score_percent?: number | null
          time_taken_seconds?: number | null
          timed?: boolean | null
          total_questions?: number | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "quiz_attempts_question_set_id_fkey"
            columns: ["question_set_id"]
            isOneToOne: false
            referencedRelation: "questions"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "quiz_attempts_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      support_tickets: {
        Row: {
          created_at: string | null
          email: string | null
          id: string
          message: string
          rating: number | null
          status: string | null
          type: string
          user_id: string | null
        }
        Insert: {
          created_at?: string | null
          email?: string | null
          id?: string
          message: string
          rating?: number | null
          status?: string | null
          type: string
          user_id?: string | null
        }
        Update: {
          created_at?: string | null
          email?: string | null
          id?: string
          message?: string
          rating?: number | null
          status?: string | null
          type?: string
          user_id?: string | null
        }
        Relationships: []
      }
      universities: {
        Row: {
          abbreviation: string | null
          created_at: string | null
          id: string
          name: string
        }
        Insert: {
          abbreviation?: string | null
          created_at?: string | null
          id?: string
          name: string
        }
        Update: {
          abbreviation?: string | null
          created_at?: string | null
          id?: string
          name?: string
        }
        Relationships: []
      }
      upload_assignments: {
        Row: {
          assigned_by_admin_user_id: string | null
          created_at: string
          id: string
          moderator_admin_user_id: string
          status: string
          upload_id: string
        }
        Insert: {
          assigned_by_admin_user_id?: string | null
          created_at?: string
          id?: string
          moderator_admin_user_id: string
          status?: string
          upload_id: string
        }
        Update: {
          assigned_by_admin_user_id?: string | null
          created_at?: string
          id?: string
          moderator_admin_user_id?: string
          status?: string
          upload_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "fk_admin"
            columns: ["assigned_by_admin_user_id"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "fk_mod"
            columns: ["moderator_admin_user_id"]
            isOneToOne: false
            referencedRelation: "admin_users"
            referencedColumns: ["id"]
          },
        ]
      }
      user_stats: {
        Row: {
          average_score: number | null
          last_active_date: string | null
          quizzes_taken: number | null
          streak_days: number | null
          total_points: number | null
          updated_at: string | null
          user_id: string
        }
        Insert: {
          average_score?: number | null
          last_active_date?: string | null
          quizzes_taken?: number | null
          streak_days?: number | null
          total_points?: number | null
          updated_at?: string | null
          user_id: string
        }
        Update: {
          average_score?: number | null
          last_active_date?: string | null
          quizzes_taken?: number | null
          streak_days?: number | null
          total_points?: number | null
          updated_at?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "user_stats_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: true
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      users: {
        Row: {
          avatar_id: string | null
          created_at: string | null
          department: string | null
          email: string
          fcm_token: string | null
          id: string
          is_premium: boolean | null
          name: string | null
          premium_expires_at: string | null
          role: string
          university: string | null
          university_abbr: string | null
        }
        Insert: {
          avatar_id?: string | null
          created_at?: string | null
          department?: string | null
          email: string
          fcm_token?: string | null
          id?: string
          is_premium?: boolean | null
          name?: string | null
          premium_expires_at?: string | null
          role: string
          university?: string | null
          university_abbr?: string | null
        }
        Update: {
          avatar_id?: string | null
          created_at?: string | null
          department?: string | null
          email?: string
          fcm_token?: string | null
          id?: string
          is_premium?: boolean | null
          name?: string | null
          premium_expires_at?: string | null
          role?: string
          university?: string | null
          university_abbr?: string | null
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      accept_moderator_invite: { Args: { p_token: string }; Returns: Json }
      broadcast_notification: {
        Args: {
          p_admin_id: string
          p_body: string
          p_target_type: string
          p_target_value: string
          p_title: string
          p_type: string
        }
        Returns: number
      }
      is_admin: { Args: never; Returns: boolean }
      notify_purchase: {
        Args: {
          p_amount: number
          p_plan_name: string
          p_reference: string
          p_user_id: string
        }
        Returns: undefined
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {},
  },
} as const
