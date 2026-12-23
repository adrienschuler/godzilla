package main

import (
	"context"
	"log/slog"

	pb "github.com/adrienschuler/godzilla/gen/presence"
)

type server struct {
	pb.UnimplementedPresenceServiceServer
	store *store
}

func (s *server) UserConnected(ctx context.Context, req *pb.UserRequest) (*pb.OnlineUsersResponse, error) {
	users := s.store.connect(req.Username)
	slog.InfoContext(ctx, "user connected", "username", req.Username, "online_count", len(users))
	return &pb.OnlineUsersResponse{Usernames: users}, nil
}

func (s *server) UserDisconnected(ctx context.Context, req *pb.UserRequest) (*pb.Empty, error) {
	s.store.disconnect(req.Username)
	slog.InfoContext(ctx, "user disconnected", "username", req.Username)
	return &pb.Empty{}, nil
}

func (s *server) SetTyping(_ context.Context, req *pb.SetTypingRequest) (*pb.Empty, error) {
	s.store.setTyping(req.Username, req.IsTyping)
	return &pb.Empty{}, nil
}

func (s *server) GetOnlineUsers(context.Context, *pb.Empty) (*pb.OnlineUsersResponse, error) {
	return &pb.OnlineUsersResponse{Usernames: s.store.onlineUsers()}, nil
}

func (s *server) GetTypingUsers(context.Context, *pb.Empty) (*pb.TypingUsersResponse, error) {
	return &pb.TypingUsersResponse{Usernames: s.store.typingUsers()}, nil
}
