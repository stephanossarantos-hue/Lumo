
import { useState } from 'react'

type Tab = 'home' | 'discover' | 'create' | 'profile'

function App() {
  const [tab, setTab] = useState<Tab>('home')
  const [following, setFollowing] = useState(false)

  return (
    <div className="min-h-screen bg-[#0B0A10] text-[#F4F2FA]">
      {/* Header */}
      <header className="flex items-center justify-between p-4">
        <h1 className="text-3xl font-extrabold text-[#FFB62E]">
          Lumo
        </h1>
        <button aria-label="Notifications">🔔</button>
      </header>

      {/* Main content */}
      <main className="p-4">
        {tab === 'home' && (
          <section>
            <h2 className="mb-4 text-2xl font-bold">For You</h2>
            <div className="flex h-[65vh] flex-col items-center justify-center rounded-2xl bg-[#211D2C]">
              <span className="text-5xl">▶</hello>
              <h3 className="mt-4 text-xl font-bold">Your video feed</h3>
              <p className="mt-2 text-sm text-gray-400">
                Videos will appear here.
              </p>
            </div>
          </section>
        )}

        {tab === 'discover' && (
          <section>
            <h2 className="mb-4 text-2xl font-bold">Discover</h2>
            <input
              placeholder="Search creators and videos..."
              className="w-full rounded-xl bg-[#211D2C] p-4 text-white outline-none"
            />
          </section>
        )}

        {tab === 'create' && (
          <section className="flex min-h-[60vh] flex-col items-center justify-center">
            <span className="text-5xl">＋</span>
            <h2 className="mt-4 text-2xl font-bold">Create a video</h2>
            <p className="mt-2 text-gray-400">
              Your video creation screen.
            </p>
          </section>
        )}

        {tab === 'profile' && (
          <section>
            <div className="flex flex-col items-center py-6">
              <div className="flex h-24 w-24 items-center justify-center rounded-full border-4 border-[#FFB62E] bg-[#30283E] text-5xl">
                👤
              </div>

              <h2 className="mt-4 text-2xl font-bold">Your Name</h2>
              <p className="text-gray-400">@yourusername</p>
              <p className="mt-2 text-sm">
                Creating little moments on Lumo.
              </p>

              <div className="mt-6 flex w-full justify-around text-center">
                <div>
                  <h3 className="text-xl font-bold">12</h3>
                  <p className="text-sm text-gray-400">Posts</p>
                </div>
                <div>
                  <h3 className="text-xl font-bold">1.2K</h3>
                  <p className="text-sm text-gray-400">Followers</p>
                </div>
                <div>
                  <h3 className="text-xl font-bold">350</h3>
                  <p className="text-sm text-gray-400">Following</p>
                </div>
              </div>

              <div className="mt-6 flex w-full gap-3">
                <button
                  onClick={() => setFollowing(!following)}
                  className="flex-1 rounded-full bg-[#FFB62E] py-3 font-bold text-black"
                >
                  {following ? 'Following' : 'Follow'}
                </button>

                <button className="flex-1 rounded-full border border-gray-600 py-3">
                  Share Profile
                </button>
              </div>
            </div>

            <div className="grid grid-cols-3 gap-1">
              {Array.from({ length: 9 }, (_, i) => (
                <div
                  key={i}
                  className="flex aspect-square items-center justify-center rounded-lg bg-[#211D2C]"
                >
                  <span className="text-3xl text-[#FFB62E]">▶</span>
                </div>
              ))}
            </div>
          </section>
        )}
      </main>

      {/* Bottom navigation */}
      <nav className="fixed bottom-0 left-0 right-0 flex justify-around border-t border-[#302B3C] bg-[#15121D] px-2 py-4">
        {([
          ['home', '⌂', 'Home'],
          ['discover', '⌕', 'Discover'],
          ['create', '+', 'Create'],
          ['profile', '●', 'Profile'],
        ] as const).map(([id, icon, label]) => (
          <button
            key={id}
            onClick={() => setTab(id)}
            className={`flex flex-col items-center gap-1 text-sm ${
              tab === id ? 'text-[#FFB62E]' : 'text-gray-400'
            }`}
          >
            <span className="text-2xl">{icon}</span>
            {label}
          </button>
        ))}
      </nav>
    </div>
  )
}

export default App
