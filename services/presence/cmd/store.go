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
	online map[string]struct{}
	typing map[string]time.Time // username -> last typing timestamp
}

func newStore() *store {
	return &store{online: make(map[string]struct{}), typing: make(map[string]time.Time)}
}

// setOnline replaces the online users, and returns them sorted.
func (s *store) setOnline(usernames []string) []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	clear(s.online)
	for _, username := range usernames {
		s.online[username] = struct{}{}
	}
	maps.DeleteFunc(s.typing, func(username string, _ time.Time) bool {
		_, online := s.online[username]
		return !online
	})
	return slices.Sorted(maps.Keys(s.online))
}

// setTyping ignores offline users: only setOnline frees an entry nobody reads.
func (s *store) setTyping(username string, isTyping bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if _, online := s.online[username]; isTyping && online {
		s.typing[username] = time.Now()
	} else {
		delete(s.typing, username)
	}
}

func (s *store) typingUsers() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	maps.DeleteFunc(s.typing, func(_ string, since time.Time) bool {
		return time.Since(since) > typingTTL
	})
	return slices.Sorted(maps.Keys(s.typing))
}
