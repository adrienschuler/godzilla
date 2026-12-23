package main

import (
	"context"
	"net"
	"slices"
	"testing"
	"testing/synctest"
	"time"

	pb "github.com/adrienschuler/godzilla/gen/presence"
	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials/insecure"
)

func TestServe(t *testing.T) {
	ctx, cancel := context.WithCancel(t.Context())
	lis, err := net.Listen("tcp", "localhost:0")
	if err != nil {
		t.Fatal(err)
	}
	served := make(chan error, 1)
	go func() { served <- serve(ctx, lis) }()

	conn, err := grpc.NewClient(lis.Addr().String(), grpc.WithTransportCredentials(insecure.NewCredentials()))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = conn.Close() })
	client := pb.NewPresenceServiceClient(conn)

	online, err := client.SetOnlineUsers(t.Context(), &pb.SetOnlineUsersRequest{Usernames: []string{"alice"}})
	if err != nil {
		t.Fatal(err)
	}
	assertUsers(t, online.Usernames, "alice")

	if _, err = client.SetTyping(t.Context(), &pb.SetTypingRequest{Username: "alice", IsTyping: true}); err != nil {
		t.Fatal(err)
	}
	typing, err := client.GetTypingUsers(t.Context(), &pb.Empty{})
	if err != nil {
		t.Fatal(err)
	}
	assertUsers(t, typing.Usernames, "alice")

	cancel()
	if err := <-served; err != nil {
		t.Fatalf("shutdown: %v", err)
	}
}

func TestSetOnlineReplacesTheList(t *testing.T) {
	s := newStore()
	assertUsers(t, s.setOnline([]string{"bob", "alice", "bob"}), "alice", "bob")
	assertUsers(t, s.setOnline([]string{"bob"}), "bob")
	assertUsers(t, s.setOnline(nil))
}

func TestTyping(t *testing.T) {
	s := newStore()
	s.setOnline([]string{"alice"})

	s.setTyping("alice", true)
	assertUsers(t, s.typingUsers(), "alice")
	s.setTyping("alice", false)
	assertUsers(t, s.typingUsers())

	s.setTyping("alice", true)
	s.setOnline(nil)
	assertUsers(t, s.typingUsers())
	s.setTyping("alice", true)
	assertUsers(t, s.typingUsers())
}

func TestTypingExpires(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		s := newStore()
		s.setOnline([]string{"alice"})
		s.setTyping("alice", true)

		time.Sleep(typingTTL)
		assertUsers(t, s.typingUsers(), "alice")
		time.Sleep(time.Second)
		assertUsers(t, s.typingUsers())
	})
}

func assertUsers(t *testing.T, got []string, want ...string) {
	t.Helper()
	if !slices.Equal(got, want) {
		t.Fatalf("got users %v, want %v", got, want)
	}
}
