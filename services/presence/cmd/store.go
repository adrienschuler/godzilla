package main

import (
	"maps"
	"slices"
	"sync"
	"time"
)

const typingTTL = 8 * time.Second

// store holds in-memory presence state: online users and typing status.
type store struct {
	mu     sync.Mutex
	online map[string]int       // username -> connection count
	typing map[string]time.Time // username -> last typing timestamp
}

func newStore() *store {
	return &store{online: make(map[string]int), typing: make(map[string]time.Time)}
}

// connect increments the connection count and returns the current online users.
func (s *store) connect(username string) []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.online[username]++
	return slices.Sorted(maps.Keys(s.online))
}

// disconnect decrements the connection count, removing the user if it reaches zero.
func (s *store) disconnect(username string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.online[username] > 1 {
		s.online[username]--
		return
	}
	delete(s.online, username)
	delete(s.typing, username)
}

// setTyping ignores offline users: only disconnect frees an entry nobody reads.
func (s *store) setTyping(username string, isTyping bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if isTyping && s.online[username] > 0 {
		s.typing[username] = time.Now()
	} else {
		delete(s.typing, username)
	}
}

func (s *store) onlineUsers() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return slices.Sorted(maps.Keys(s.online))
}

func (s *store) typingUsers() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	maps.DeleteFunc(s.typing, func(_ string, since time.Time) bool {
		return time.Since(since) > typingTTL
	})
	return slices.Sorted(maps.Keys(s.typing))
}
