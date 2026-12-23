package main

import (
	"context"

	pb "github.com/adrienschuler/godzilla/gen/presence"
)

type server struct {
	pb.UnimplementedPresenceServiceServer
	store *store
}

func (s *server) SetOnlineUsers(_ context.Context, req *pb.SetOnlineUsersRequest) (*pb.OnlineUsersResponse, error) {
	return &pb.OnlineUsersResponse{Usernames: s.store.setOnline(req.Usernames)}, nil
}

func (s *server) SetTyping(_ context.Context, req *pb.SetTypingRequest) (*pb.Empty, error) {
	s.store.setTyping(req.Username, req.IsTyping)
	return &pb.Empty{}, nil
}

func (s *server) GetTypingUsers(context.Context, *pb.Empty) (*pb.TypingUsersResponse, error) {
	return &pb.TypingUsersResponse{Usernames: s.store.typingUsers()}, nil
}
