# Supabase Setup Instructions for Plant mate

To fully utilize Plant mate's backend features, you must configure a Supabase project.

## 1. Project Creation
1. Go to [database.new](https://database.new) and create a new project.
2. Once created, go to **Project Settings -> API**.
3. Copy the `Project URL` and `anon public` key.
4. Paste these into your `.env` file under `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

## 2. Authentication Setup
1. Go to **Authentication -> Providers**.
2. Enable **Email** provider.
3. (Optional) Disable "Confirm email" if you want instant signups during development.

## 3. Database Schema
Run the following SQL in the **SQL Editor**:

```sql
-- Create Plants table
CREATE TABLE public.plants (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  species TEXT,
  health_status TEXT DEFAULT 'Healthy',
  last_watered TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  image_url TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable RLS (Row Level Security)
ALTER TABLE public.plants ENABLE ROW LEVEL SECURITY;

-- Create Policies
CREATE POLICY "Users can view their own plants" 
ON public.plants FOR SELECT 
USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own plants" 
ON public.plants FOR INSERT 
WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own plants" 
ON public.plants FOR UPDATE 
USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own plants" 
ON public.plants FOR DELETE 
USING (auth.uid() = user_id);

-- Create Chat History table (Optional for persisting AI chats)
CREATE TABLE public.chat_history (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  role TEXT NOT NULL, -- 'user' or 'assistant'
  content TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.chat_history ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage their chat history" 
ON public.chat_history FOR ALL 
USING (auth.uid() = user_id);
```

## 4. Storage Bucket
1. Go to **Storage**.
2. Create a new bucket named `plant_images`.
3. Set it to **Public**.
4. Add an RLS policy for the bucket allowing authenticated users to upload files.
