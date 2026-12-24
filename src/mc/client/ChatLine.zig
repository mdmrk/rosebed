const ChatLine = @This();

message: []const u8,
update_counter: i32,

/// java: ChatLine.<init>(Ljava/lang/String;)V
pub fn init(message: []const u8) ChatLine {
    return .{ .message = message, .update_counter = 0 };
}
