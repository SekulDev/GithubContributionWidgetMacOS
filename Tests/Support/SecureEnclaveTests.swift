import Testing

// Many parallel Secure Enclave requests make the system service hang, so
// every suite that uses AccountStore has to be nested here.
@Suite(.serialized) enum SecureEnclaveTests {}
